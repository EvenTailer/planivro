import 'package:drift/native.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planivro/app/planivro_app.dart';
import 'package:planivro/app/workspace/account_workspace_controller.dart';
import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/network/json_api.dart';
import 'package:planivro/features/notes/presentation/notes_view.dart';

import 'support/auth_fakes.dart';
import 'support/workspace_harness.dart';

class _ObservedCloseDatabase extends PlanivroDatabase {
  _ObservedCloseDatabase() : super(NativeDatabase.memory());
  bool closed = false;
  String accountScope = 'local';
  List<Map<String, dynamic>> notesAtClose = [];

  @override
  Future<void> close() async {
    if (!closed) notesAtClose = await readEntities('note', accountScope);
    closed = true;
    await super.close();
  }
}

Widget workspaceHost(
  AccountWorkspaceController workspaces,
  void Function(WorkspaceController, Future<bool> Function()?) onFlushChanged,
) => Directionality(
  textDirection: TextDirection.ltr,
  child: AnimatedBuilder(
    animation: workspaces,
    builder: (_, _) {
      final workspace = workspaces.workspace;
      final blocked = workspaces.switching || workspaces.error != null;
      return Stack(
        alignment: Alignment.topLeft,
        children: [
          if (workspace != null)
            Positioned.fill(
              child: ExcludeFocus(
                excluding: blocked,
                child: IgnorePointer(
                  ignoring: blocked,
                  child: PlanivroApp(
                    key: ValueKey(workspace),
                    controller: workspace,
                    onWorkspaceFlushChanged: onFlushChanged,
                  ),
                ),
              ),
            ),
          if (blocked)
            const Positioned.fill(
              child: AbsorbPointer(child: ColoredBox(color: Colors.white)),
            ),
        ],
      );
    },
  ),
);

Future<NotesViewState> editPendingNote(
  WidgetTester tester,
  WorkspaceController workspace,
) async {
  await tester.tap(find.widgetWithText(ListTile, 'Заметки'));
  await settleWorkspace(tester, workspace);
  await tester.tap(find.widgetWithText(ListTile, 'Старая заметка'));
  await settleWorkspace(tester, workspace);
  final state = tester.state<NotesViewState>(find.byType(NotesView));
  final editor = tester.widget<quill.QuillEditor>(
    find.byType(quill.QuillEditor),
  );
  editor.controller.replaceText(
    0,
    0,
    'Не потерять мысль',
    const TextSelection.collapsed(offset: 17),
  );
  await tester.pump();
  expect(
    workspace.notes.single.plainText,
    '\n',
    reason: 'the note is still in its editor debounce, not the database queue',
  );
  return state;
}

void main() {
  for (final mode in ['login', 'failure', 'revocation']) {
    final failFirstFlush = mode == 'failure';
    final revoked = mode == 'revocation';
    testWidgets(
      failFirstFlush
          ? 'failed account retirement keeps the notes editor and its flush guard alive for retry'
          : revoked
          ? 'background session revocation preserves a debounced private note before detaching its account'
          : 'identity change outside the profile flushes an editor note before closing its database',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final database = _ObservedCloseDatabase();
        var denyAccess = false;
        final account = authController(
          FakeAuthTransport((call) {
            if (denyAccess &&
                (call.path == 'auth/me' || call.path == 'auth/refresh')) {
              throw const ApiFailure('session_revoked', status: 401);
            }
            return authLoginResponse();
          }),
          FakeAccountVault(),
        );
        if (revoked) {
          await pumpWorkspaceOperation(tester, () async {
            await account.initialize();
            await account.login('private@example.com', 'a long test password');
          });
        }
        final initialId = account.workspaceId ?? 'local';
        database.accountScope = initialId;
        final opened = <String>[];
        final workspaces = AccountWorkspaceController(
          allowLocalWorkspace: true,
          account: account,
          openWorkspace: (id) async {
            opened.add(id);
            return WorkspaceFactory.withDatabase(
              id == initialId ? database : PlanivroDatabase.memory(),
              accountId: id,
            );
          },
        );
        addTearDown(() async {
          if (!database.closed) {
            await tester.runAsync(
              () => database.customStatement(
                'DROP TRIGGER IF EXISTS reject_retired_note',
              ),
            );
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await pumpWorkspaceOperation(tester, workspaces.close);
          workspaces.dispose();
          account.dispose();
        });
        await pumpWorkspaceOperation(tester, workspaces.initialize);
        final previous = workspaces.workspace!;
        await pumpWorkspaceOperation(
          tester,
          () => previous.saveNote(PlanivroNote(title: 'Старая заметка')),
        );
        Future<bool> Function()? registeredFlush;
        await tester.pumpWidget(
          workspaceHost(workspaces, (owner, handler) {
            if (owner == previous) registeredFlush = handler;
            workspaces.setFlushHandler(owner, handler);
          }),
        );
        final editorState = await editPendingNote(tester, previous);
        if (failFirstFlush) {
          await tester.runAsync(
            () => database.customStatement('''
        CREATE TEMP TRIGGER reject_retired_note BEFORE INSERT ON notes
        BEGIN SELECT RAISE(ABORT, 'retired note write failed'); END
      '''),
          );
        }
        if (revoked) {
          denyAccess = true;
          await pumpWorkspaceOperation(
            tester,
            () => expectLater(
              account.refreshProfile(),
              throwsA(isA<ApiFailure>()),
            ),
          );
          expect(account.requiresSignIn, isTrue);
        } else {
          await pumpWorkspaceOperation(
            tester,
            () => account.login('next@example.com', 'a long test password'),
          );
        }
        if (failFirstFlush) {
          await waitForWorkspaceUI(
            tester,
            () => workspaces.error != null,
            description: 'failed retirement surfaced',
          );
          expect(workspaces.workspace, same(previous));
          expect(database.closed, isFalse);
          expect(opened, ['local']);
          expect(
            tester.state<NotesViewState>(find.byType(NotesView)),
            same(editorState),
          );
          expect(
            registeredFlush,
            isNotNull,
            reason: 'the old shell must retain its exit/flush guard',
          );
          expect(
            await pumpWorkspaceOperation(tester, registeredFlush!),
            isFalse,
          );
          await tester.runAsync(
            () => database.customStatement('DROP TRIGGER reject_retired_note'),
          );
          await pumpWorkspaceOperation(tester, workspaces.retry);
        }
        await waitForWorkspaceUI(
          tester,
          () =>
              !workspaces.switching &&
              workspaces.workspace?.accountId ==
                  (account.workspaceId ?? 'local'),
          description: 'new isolated workspace ready',
        );
        expect(database.closed, isTrue);
        expect(
          database.notesAtClose.single['plainText'],
          'Не потерять мысль\n',
        );
        expect(workspaces.workspace!.notes, isEmpty);
        expect(find.text('Старая заметка'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
