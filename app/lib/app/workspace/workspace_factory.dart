import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../core/database/planivro_database.dart';
import '../../features/lists/data/list_repository.dart';
import '../../features/notes/data/note_repository.dart';
import '../../features/tasks/data/task_draft_repository.dart';
import '../../features/tasks/data/task_repository.dart';
import 'sqlite_workspace_store.dart';
import 'workspace_controller.dart';

export 'workspace_controller.dart';

class WorkspaceFactory {
  static Future<WorkspaceController> open({
    String? databasePath,
    String accountId = 'local',
  }) async {
    _validateAccount(accountId);
    if (databasePath == null) {
      final directory = await getApplicationSupportDirectory();
      databasePath = path.join(
        directory.path,
        'Planivro',
        'workspace_$accountId.sqlite',
      );
    }
    return withDatabase(
      await PlanivroDatabase.openFile(databasePath),
      accountId: accountId,
    );
  }

  static Future<WorkspaceController> withDatabase(
    PlanivroDatabase database, {
    String accountId = 'local',
  }) async {
    _validateAccount(accountId);
    final controller = WorkspaceController(
      SqliteWorkspaceStore(
        database: database,
        accountId: accountId,
        tasks: TaskRepository(database, accountId),
        lists: ListRepository(database, accountId),
        notes: NoteRepository(database, accountId),
        drafts: TaskDraftRepository(database, accountId),
      ),
    );
    try {
      await controller.initialize();
      return controller;
    } catch (_) {
      await database.close();
      rethrow;
    }
  }

  static void _validateAccount(String accountId) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(accountId)) {
      throw ArgumentError('Недопустимый идентификатор пространства');
    }
  }
}
