import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:uuid/uuid.dart';

class EntityWrite {
  const EntityWrite(this.kind, this.id, this.payload, {this.deleted = false});

  final String kind;
  final String id;
  final Map<String, Object?> payload;
  final bool deleted;
}

class PlanivroDatabase extends GeneratedDatabase {
  PlanivroDatabase(super.executor);

  factory PlanivroDatabase.memory() =>
      PlanivroDatabase(NativeDatabase.memory());

  static Future<PlanivroDatabase> openFile(String path) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    return PlanivroDatabase(NativeDatabase.createInBackground(file));
  }

  static const _tables = {
    'task': 'tasks',
    'list': 'task_lists',
    'note': 'notes',
    'occurrence': 'task_occurrences',
  };

  String tableFor(String kind) =>
      _tables[kind] ?? (throw ArgumentError('Unknown entity kind'));

  @override
  int get schemaVersion => 4;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      for (final table in _tables.values) {
        await customStatement('''CREATE TABLE $table (
          user_id TEXT NOT NULL, id TEXT NOT NULL, payload TEXT NOT NULL,
          revision INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY(user_id, id)
        )''');
      }
      await customStatement('''CREATE TABLE outbox (
        operation_id TEXT PRIMARY KEY, user_id TEXT NOT NULL,
        entity_kind TEXT NOT NULL, entity_id TEXT NOT NULL,
        payload TEXT NOT NULL, created_at TEXT NOT NULL
      )''');
      await customStatement('CREATE INDEX outbox_by_user ON outbox(user_id)');
      await _createTaskDrafts();
      await _createSync();
      await _createBoardOrder();
    },
    onUpgrade: (_, from, to) async {
      if (from < 2) await _createTaskDrafts();
      if (from < 3) await _createSync();
      if (from < 4) await _createBoardOrder();
    },
  );

  Future<void> _createBoardOrder() =>
      customStatement('''CREATE TABLE IF NOT EXISTS board_day_order (
    user_id TEXT NOT NULL, day TEXT NOT NULL, task_keys TEXT NOT NULL,
    PRIMARY KEY(user_id, day)
  )''');

  Future<Map<String, List<String>>> readBoardOrder(String accountId) async {
    final rows = await customSelect(
      'SELECT day, task_keys FROM board_day_order WHERE user_id = ?',
      variables: [Variable(accountId)],
    ).get();
    return {
      for (final row in rows)
        row.read<String>('day'):
            (jsonDecode(row.read<String>('task_keys')) as List).cast<String>(),
    };
  }

  Future<void> writeBoardOrder(
    String accountId,
    String day,
    List<String> taskKeys,
  ) => customStatement(
    '''INSERT INTO board_day_order(user_id, day, task_keys) VALUES (?, ?, ?)
    ON CONFLICT(user_id, day) DO UPDATE SET task_keys = excluded.task_keys''',
    [accountId, day, jsonEncode(taskKeys)],
  );

  Future<void> _createSync() async {
    // An older client can reset user_version while leaving newer tables intact.
    final columns = (await customSelect(
      'PRAGMA table_info(outbox)',
    ).get()).map((row) => row.read<String>('name')).toSet();
    if (!columns.contains('base_revision')) {
      await customStatement(
        'ALTER TABLE outbox ADD COLUMN base_revision INTEGER',
      );
    }
    if (!columns.contains('wire_payload')) {
      await customStatement('ALTER TABLE outbox ADD COLUMN wire_payload TEXT');
    }
    await customStatement('''CREATE TABLE IF NOT EXISTS sync_state (
      user_id TEXT PRIMARY KEY, cursor TEXT
    )''');
    await customStatement('''CREATE TABLE IF NOT EXISTS sync_records (
      user_id TEXT NOT NULL, entity_kind TEXT NOT NULL, entity_id TEXT NOT NULL,
      revision INTEGER NOT NULL, record TEXT NOT NULL,
      PRIMARY KEY(user_id, entity_kind, entity_id)
    )''');
    await customStatement('''CREATE TABLE IF NOT EXISTS sync_conflicts (
      user_id TEXT NOT NULL, entity_kind TEXT NOT NULL, entity_id TEXT NOT NULL,
      result TEXT NOT NULL, PRIMARY KEY(user_id, entity_kind, entity_id)
    )''');
    // Earlier clients never uploaded their outbox; only each chain's head starts
    // at server revision zero. Later snapshots depend on its acknowledgement.
    await customStatement('''UPDATE outbox SET base_revision = 0
      WHERE base_revision IS NULL AND wire_payload IS NULL AND rowid IN (
      SELECT MIN(rowid) FROM outbox GROUP BY user_id, entity_kind, entity_id
    )''');
  }

  Future<void> _createTaskDrafts() =>
      customStatement('''CREATE TABLE task_drafts (
    user_id TEXT PRIMARY KEY, payload TEXT NOT NULL
  )''');

  Future<Map<String, dynamic>?> readTaskDraft(String accountId) async {
    final row = await customSelect(
      'SELECT payload FROM task_drafts WHERE user_id = ?',
      variables: [Variable<String>(accountId)],
    ).getSingleOrNull();
    return row == null
        ? null
        : jsonDecode(row.read<String>('payload')) as Map<String, dynamic>;
  }

  Future<void> writeTaskDraft(String accountId, Map<String, Object?> payload) =>
      customStatement(
        '''INSERT INTO task_drafts(user_id, payload) VALUES (?, ?)
    ON CONFLICT(user_id) DO UPDATE SET payload = excluded.payload''',
        [accountId, jsonEncode(payload)],
      );

  Future<List<Map<String, dynamic>>> readEntities(
    String kind,
    String accountId,
  ) async {
    final rows = await customSelect(
      'SELECT payload FROM ${tableFor(kind)} WHERE user_id = ? AND deleted = 0 ORDER BY rowid',
      variables: [Variable<String>(accountId)],
    ).get();
    return rows
        .map(
          (row) =>
              jsonDecode(row.read<String>('payload')) as Map<String, dynamic>,
        )
        .toList();
  }

  Future<void> writeEntities(
    String accountId,
    List<EntityWrite> writes,
  ) => transaction(() async {
    for (final write in writes) {
      final table = tableFor(write.kind);
      final payload = jsonEncode(write.payload);
      await customStatement(
        '''INSERT INTO $table(user_id, id, payload, deleted)
        VALUES (?, ?, ?, ?) ON CONFLICT(user_id, id) DO UPDATE SET
        payload = excluded.payload, deleted = excluded.deleted, revision = revision + 1''',
        [accountId, write.id, payload, write.deleted ? 1 : 0],
      );
      final revisionRow = await customSelect(
        'SELECT revision FROM $table WHERE user_id = ? AND id = ?',
        variables: [Variable<String>(accountId), Variable<String>(write.id)],
      ).getSingle();
      final operation = {
        'userId': accountId,
        'entity': write.kind,
        'id': write.id,
        'revision': revisionRow.read<int>('revision'),
        'deleted': write.deleted,
        'data': write.payload,
      };
      // Local drafts have never been sent; replace their snapshot with a new
      // operation ID. Sync must lease operations before enabling this elsewhere.
      if (accountId == 'local' && write.kind == 'note' && !write.deleted) {
        await customStatement(
          '''DELETE FROM outbox WHERE user_id = ? AND entity_kind = 'note'
              AND entity_id = ? AND json_extract(payload, '\$.deleted') = 0''',
          [accountId, write.id],
        );
      }
      final previous = await customSelect(
        '''SELECT 1 FROM outbox WHERE user_id = ? AND entity_kind = ?
           AND entity_id = ? LIMIT 1''',
        variables: [
          Variable(accountId),
          Variable(write.kind),
          Variable(write.id),
        ],
      ).getSingleOrNull();
      final remote = await customSelect(
        '''SELECT revision FROM sync_records WHERE user_id = ?
           AND entity_kind = ? AND entity_id = ?''',
        variables: [
          Variable(accountId),
          Variable(write.kind),
          Variable(write.id),
        ],
      ).getSingleOrNull();
      await customStatement(
        '''INSERT INTO outbox
        (operation_id, user_id, entity_kind, entity_id, payload, created_at, base_revision)
        VALUES (?, ?, ?, ?, ?, ?, ?)''',
        [
          const Uuid().v4(),
          accountId,
          write.kind,
          write.id,
          jsonEncode(operation),
          DateTime.now().toUtc().toIso8601String(),
          previous == null ? remote?.read<int>('revision') ?? 0 : null,
        ],
      );
    }
  });

  Future<int> pendingCount(String accountId) async {
    final row = await customSelect(
      'SELECT COUNT(*) AS total FROM outbox WHERE user_id = ?',
      variables: [Variable<String>(accountId)],
    ).getSingle();
    return row.read<int>('total');
  }
}
