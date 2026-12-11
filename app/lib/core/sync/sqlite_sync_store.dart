import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/planivro_database.dart';
import '../network/api_failure.dart';
import 'completion_sync.dart';
import 'sync_record.dart';

/// Owns only sync metadata and remote writes; local mutations keep their outbox.
class SqliteSyncStore {
  SqliteSyncStore(this.db, this.accountId, {required this.validate});
  final PlanivroDatabase db;
  final String accountId;
  final void Function(SyncRecord record) validate;

  List<Variable> _key(String entity, String id) => [
    Variable(accountId),
    Variable(entity),
    Variable(id),
  ];

  String _cursorKey(bool boardOrder) =>
      boardOrder ? '$accountId/board-order' : accountId;

  Future<String?> cursor({bool boardOrder = false}) async =>
      (await db
              .customSelect(
                'SELECT cursor FROM sync_state WHERE user_id = ?',
                variables: [Variable(_cursorKey(boardOrder))],
              )
              .getSingleOrNull())
          ?.readNullable<String>('cursor');

  Future<Map<String, dynamic>?> lease({
    bool supportsOccurrenceCancellation = true,
    bool supportsBoardOrder = true,
    bool supportsCompletionDates = true,
  }) => db.transaction(() async {
    final row = await db
        .customSelect(
          '''SELECT o.* FROM outbox o
      WHERE o.user_id = ?
      AND (? = 1 OR o.entity_kind != 'occurrence'
           OR COALESCE(json_extract(o.payload, '\$.data.cancelled'), 0) != 1)
      AND (? = 1 OR o.entity_kind != 'board_order')
      AND NOT EXISTS (
        SELECT 1 FROM sync_conflicts c WHERE c.user_id = o.user_id
        AND c.entity_kind = o.entity_kind AND c.entity_id = o.entity_id)
      AND NOT EXISTS (SELECT 1 FROM outbox p WHERE p.user_id = o.user_id
        AND p.entity_kind = o.entity_kind AND p.entity_id = o.entity_id AND p.rowid < o.rowid)
      ORDER BY o.rowid LIMIT 1''',
          variables: [
            Variable(accountId),
            Variable(supportsOccurrenceCancellation ? 1 : 0),
            Variable(supportsBoardOrder ? 1 : 0),
          ],
        )
        .getSingleOrNull();
    if (row == null) return null;
    final wire = row.readNullable<String>('wire_payload');
    if (wire != null) return jsonDecode(wire) as Map<String, dynamic>;
    final payload =
        jsonDecode(row.read<String>('payload')) as Map<String, dynamic>;
    final base = row.readNullable<int>('base_revision');
    if (base == null) throw StateError('Outbox chain lost its predecessor');
    final kind = row.read<String>('entity_kind');
    final data = payload['data'] as Map<String, dynamic>;
    if (!supportsCompletionDates && tracksCompletionDate(kind)) {
      data.remove('completedOn');
    }
    final envelope = <String, dynamic>{
      'operationId': row.read<String>('operation_id'),
      'entity': kind,
      'id': row.read<String>('entity_id'),
      'baseRevision': base,
      'deleted': payload['deleted'],
      'data': data,
    };
    await db.customStatement(
      'UPDATE outbox SET wire_payload = ? WHERE operation_id = ? AND user_id = ?',
      [jsonEncode(envelope), envelope['operationId'], accountId],
    );
    return envelope;
  });

  Future<SyncRecord?> _remote(String entity, String id) async {
    final row = await db.customSelect(
      '''SELECT record FROM sync_records
      WHERE user_id = ? AND entity_kind = ? AND entity_id = ?''',
      variables: _key(entity, id),
    ).getSingleOrNull();
    return row == null
        ? null
        : SyncRecord.parse(jsonDecode(row.read<String>('record')));
  }

  Future<bool> _pending(String entity, String id) async =>
      await db.customSelect(
        '''SELECT 1 FROM outbox WHERE user_id = ?
      AND entity_kind = ? AND entity_id = ? LIMIT 1''',
        variables: _key(entity, id),
      ).getSingleOrNull() !=
      null;

  Future<void> _remember(SyncRecord record) async {
    validate(record);
    final previous = await _remote(record.entity, record.id);
    if (previous != null && previous.revision > record.revision) return;
    await db.customStatement(
      '''INSERT INTO sync_records VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(user_id, entity_kind, entity_id) DO UPDATE SET
      revision = excluded.revision, record = excluded.record''',
      [
        accountId,
        record.entity,
        record.id,
        record.revision,
        jsonEncode(record.toJson()),
      ],
    );
  }

  Future<void> _apply(
    SyncRecord record, {
    bool retainLegacyDate = true,
    bool acknowledgeLegacyDate = false,
  }) async {
    final data = retainLegacyDate
        ? await retainLegacyCompletionDate(
            db,
            accountId,
            record,
            acceptNull: acknowledgeLegacyDate,
          )
        : record.data;
    await db.customStatement(
      '''INSERT INTO ${db.tableFor(record.entity)}
      (user_id, id, payload, revision, deleted) VALUES (?, ?, ?, 1, ?)
      ON CONFLICT(user_id, id) DO UPDATE SET payload = excluded.payload,
      revision = revision + 1, deleted = excluded.deleted''',
      [accountId, record.id, jsonEncode(data), record.deleted ? 1 : 0],
    );
  }

  Future<void> applyPage(
    Map<String, dynamic> page, {
    bool boardOrder = false,
  }) => db.transaction(() async {
    if (page['changes'] is! List ||
        page['nextCursor'] is! String ||
        page['hasMore'] is! bool) {
      throw const ApiFailure('invalid_server_response');
    }
    for (final value in page['changes'] as List) {
      final record = SyncRecord.parse(value);
      if ((record.entity == 'board_order') != boardOrder) {
        throw const ApiFailure('invalid_server_response');
      }
      final alreadySeen = await _remote(record.entity, record.id);
      if (alreadySeen != null && alreadySeen.revision >= record.revision) {
        continue;
      }
      await _remember(record);
      if (!await _pending(record.entity, record.id)) {
        await _apply(record);
      }
    }
    // Cursor and every record in its page commit or roll back together.
    await db.customStatement(
      '''INSERT INTO sync_state VALUES (?, ?)
      ON CONFLICT(user_id) DO UPDATE SET cursor = excluded.cursor''',
      [_cursorKey(boardOrder), page['nextCursor']],
    );
  });

  Future<void> acknowledge(Map<String, dynamic> operation, dynamic value) =>
      db.transaction(() async {
        if (value is! Map<String, dynamic> ||
            value['operationId'] != operation['operationId']) {
          throw const ApiFailure('invalid_server_response');
        }
        final entity = operation['entity'] as String;
        final id = operation['id'] as String;
        if (value['status'] == 'conflict') {
          final remote = value['current'] == null
              ? null
              : SyncRecord.parse(value['current']);
          if (remote != null) {
            _checkIdentity(remote, entity, id);
            await _remember(remote);
          }
          await db.customStatement(
            '''INSERT INTO sync_conflicts VALUES (?, ?, ?, ?)
        ON CONFLICT(user_id, entity_kind, entity_id) DO UPDATE SET result = excluded.result''',
            [accountId, entity, id, jsonEncode(value)],
          );
          return;
        }
        if (value['status'] != 'accepted') {
          throw const ApiFailure('invalid_server_response');
        }
        final record = SyncRecord.parse(value['record']);
        _checkIdentity(record, entity, id);
        await _remember(record);
        await db.customStatement(
          'DELETE FROM outbox WHERE user_id = ? AND operation_id = ?',
          [accountId, operation['operationId']],
        );
        await db.customStatement(
          '''UPDATE outbox SET base_revision = ?
      WHERE user_id = ? AND rowid = (SELECT MIN(rowid) FROM outbox
      WHERE user_id = ? AND entity_kind = ? AND entity_id = ?)
      AND base_revision IS NULL''',
          [record.revision, accountId, accountId, entity, id],
        );
        if (!await _pending(entity, id)) {
          final latest = (await _remote(entity, id))!;
          final wireData = operation['data'] as Map<String, dynamic>;
          await _apply(
            latest,
            acknowledgeLegacyDate:
                latest.revision == record.revision &&
                !wireData.containsKey('completedOn'),
          );
        }
      });

  void _checkIdentity(SyncRecord record, String entity, String id) {
    if (record.entity != entity || record.id != id) {
      throw const ApiFailure('invalid_server_response');
    }
  }

  Future<List<SyncConflict>> conflicts() async {
    final rows = await db
        .customSelect(
          'SELECT * FROM sync_conflicts WHERE user_id = ?',
          variables: [Variable(accountId)],
        )
        .get();
    final result = <SyncConflict>[];
    for (final row in rows) {
      final entity = row.read<String>('entity_kind');
      final id = row.read<String>('entity_id');
      final local = await db
          .customSelect(
            'SELECT payload, deleted FROM ${db.tableFor(entity)} WHERE user_id = ? AND id = ?',
            variables: [Variable(accountId), Variable(id)],
          )
          .getSingle();
      result.add(
        SyncConflict(
          entity,
          id,
          jsonDecode(local.read<String>('payload')) as Map<String, dynamic>,
          await _remote(entity, id),
          local.read<int>('deleted') != 0,
          reason:
              (jsonDecode(row.read<String>('result')) as Map)['error']
                  as String?,
        ),
      );
    }
    return result;
  }

  Future<void> resolve(
    String entity,
    String id, {
    required bool keepLocal,
    int? expectedRevision,
  }) => db.transaction(() async {
    final conflict = await db.customSelect(
      '''SELECT 1 FROM sync_conflicts WHERE user_id = ?
      AND entity_kind = ? AND entity_id = ?''',
      variables: _key(entity, id),
    ).getSingleOrNull();
    if (conflict == null) throw StateError('Conflict already resolved');
    final local = await db
        .customSelect(
          'SELECT payload, deleted FROM ${db.tableFor(entity)} WHERE user_id = ? AND id = ?',
          variables: [Variable(accountId), Variable(id)],
        )
        .getSingle();
    final remote = await _remote(entity, id);
    if (expectedRevision != null &&
        (remote?.revision ?? 0) != expectedRevision) {
      throw StateError('Server version changed; review it again');
    }
    await db.customStatement(
      'DELETE FROM outbox WHERE user_id = ? AND entity_kind = ? AND entity_id = ?',
      [accountId, entity, id],
    );
    await db.customStatement(
      'DELETE FROM sync_conflicts WHERE user_id = ? AND entity_kind = ? AND entity_id = ?',
      [accountId, entity, id],
    );
    if (keepLocal) {
      if (remote == null && local.read<int>('deleted') != 0) return;
      await db.writeEntities(accountId, [
        EntityWrite(
          entity,
          id,
          jsonDecode(local.read<String>('payload')) as Map<String, dynamic>,
          deleted: local.read<int>('deleted') != 0,
        ),
      ]);
    } else if (remote != null) {
      await _apply(remote, retainLegacyDate: false);
    } else {
      await db.customStatement(
        'UPDATE ${db.tableFor(entity)} SET deleted = 1 WHERE user_id = ? AND id = ?',
        [accountId, id],
      );
    }
  });

  Future<int> pendingCount() => db.pendingCount(accountId);

  Future<bool> importLegacyBoardOrders() =>
      db.importLegacyBoardOrders(accountId);

  Future<void> recoverCompletionDates() =>
      queueLegacyCompletionDates(db, accountId);

  Future<bool> hasPendingBoardOrder() async =>
      await db
          .customSelect(
            '''SELECT 1 FROM outbox WHERE user_id = ? AND entity_kind = 'board_order'
        UNION ALL SELECT 1 FROM board_day_order WHERE user_id = ? LIMIT 1''',
            variables: [Variable(accountId), Variable(accountId)],
          )
          .getSingleOrNull() !=
      null;

  Future<bool> hasPendingOccurrenceCancellation() async =>
      await db
          .customSelect(
            '''SELECT 1 FROM outbox WHERE user_id = ? AND entity_kind = 'occurrence'
        AND json_extract(payload, '\$.data.cancelled') = 1 LIMIT 1''',
            variables: [Variable(accountId)],
          )
          .getSingleOrNull() !=
      null;

  Future<void> reject(Map<String, dynamic> operation, String code) =>
      db.customStatement(
        '''INSERT INTO sync_conflicts VALUES (?, ?, ?, ?)
    ON CONFLICT(user_id, entity_kind, entity_id) DO UPDATE SET result = excluded.result''',
        [
          accountId,
          operation['entity'],
          operation['id'],
          jsonEncode({'incoming': operation, 'error': code}),
        ],
      );
}
