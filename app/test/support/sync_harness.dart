import 'package:planivro/app/workspace/workspace_factory.dart';
import 'package:planivro/app/workspace/sqlite_workspace_store.dart';
import 'package:planivro/app/workspace/workspace_sync_codec.dart';
import 'package:planivro/core/database/planivro_database.dart';
import 'package:planivro/core/sync/sqlite_sync_store.dart';
import 'package:planivro/core/sync/sync_engine.dart';

class SyncDevice {
  SyncDevice._(this.workspace, this.engine);
  final WorkspaceController workspace;
  final SyncEngine engine;
  SqliteSyncStore get sync => engine.store;
  PlanivroDatabase get database =>
      (workspace.store as SqliteWorkspaceStore).database;

  static Future<SyncDevice> open({
    required String path,
    required String accountId,
    required SyncRequest request,
  }) async {
    final workspace = await WorkspaceFactory.withDatabase(
      await PlanivroDatabase.openFile(path),
      accountId: accountId,
    );
    return SyncDevice._(
      workspace,
      SyncEngine(
        store: SqliteSyncStore(
          (workspace.store as SqliteWorkspaceStore).database,
          accountId,
          validate: validateWorkspaceSyncRecord,
        ),
        request: request,
        beforeApply: () async {
          await workspace.flushPendingWrites();
          return true;
        },
        onApplied: workspace.refresh,
      ),
    );
  }

  Future<void> close() async {
    await engine.stop();
    await workspace.close();
    workspace.dispose();
  }
}
