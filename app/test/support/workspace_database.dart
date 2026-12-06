import 'package:planivro/app/workspace/sqlite_workspace_store.dart';
import 'package:planivro/app/workspace/workspace_controller.dart';
import 'package:planivro/core/database/planivro_database.dart';

/// Fault injection belongs in persistence tests, not in the controller API.
PlanivroDatabase databaseOf(WorkspaceController workspace) =>
    (workspace.store as SqliteWorkspaceStore).database;
