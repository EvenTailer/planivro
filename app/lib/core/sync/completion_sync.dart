import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/planivro_database.dart';
import 'sync_record.dart';

bool tracksCompletionDate(String kind) =>
    kind == 'task' || kind == 'occurrence';

/// Older servers return the completion flag but have no place for its date.
Future<Map<String, dynamic>> retainLegacyCompletionDate(
  PlanivroDatabase db,
  String accountId,
  SyncRecord record, {
  bool acceptNull = false,
}) async {
  final data = record.data;
  if (record.deleted ||
      !tracksCompletionDate(record.entity) ||
      (data.containsKey('completedOn') &&
          (!acceptNull || data['completedOn'] != null)) ||
      data['completed'] != true ||
      data['cancelled'] == true) {
    return data;
  }
  final row = await db
      .customSelect(
        '''SELECT json_extract(payload, '\$.completedOn') AS completed_on
       FROM ${db.tableFor(record.entity)} WHERE user_id = ? AND id = ?
       AND deleted = 0 AND json_extract(payload, '\$.completed') = 1
       AND COALESCE(json_extract(payload, '\$.cancelled'), 0) = 0''',
        variables: [Variable(accountId), Variable(record.id)],
      )
      .getSingleOrNull();
  final completion = row?.readNullable<String>('completed_on');
  return completion == null ? data : {...data, 'completedOn': completion};
}

/// Publish dates already committed through a legacy server after its upgrade.
Future<void> queueLegacyCompletionDates(
  PlanivroDatabase db,
  String accountId,
) => db.transaction(() async {
  for (final kind in ['task', 'occurrence']) {
    final rows = await db
        .customSelect(
          '''SELECT p.id, p.payload FROM ${db.tableFor(kind)} p
         JOIN sync_records s ON s.user_id = p.user_id
           AND s.entity_id = p.id AND s.entity_kind = ?
         WHERE p.user_id = ? AND p.deleted = 0
           AND json_extract(p.payload, '\$.completed') = 1
           AND json_extract(p.payload, '\$.completedOn') IS NOT NULL
           AND COALESCE(json_extract(p.payload, '\$.cancelled'), 0) = 0
           AND json_extract(s.record, '\$.deleted') = 0
           AND json_extract(s.record, '\$.data.completed') = 1
           AND COALESCE(json_extract(s.record, '\$.data.cancelled'), 0) = 0
           AND json_extract(s.record, '\$.data.completedOn') IS NULL
           AND NOT EXISTS (SELECT 1 FROM outbox o WHERE o.user_id = p.user_id
             AND o.entity_kind = s.entity_kind AND o.entity_id = p.id)
           AND NOT EXISTS (SELECT 1 FROM sync_conflicts c WHERE c.user_id = p.user_id
             AND c.entity_kind = s.entity_kind AND c.entity_id = p.id)
         LIMIT 50''',
          variables: [Variable(kind), Variable(accountId)],
        )
        .get();
    if (rows.isEmpty) continue;
    await db.writeEntities(accountId, [
      for (final row in rows)
        EntityWrite(
          kind,
          row.read<String>('id'),
          jsonDecode(row.read<String>('payload')) as Map<String, dynamic>,
        ),
    ]);
  }
});
