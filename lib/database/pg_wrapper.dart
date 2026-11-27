import 'package:postgres/postgres.dart';

class PgExecutor {
  Session session;
  final Future<Session> Function()? onReconnect;
  PgExecutor(this.session, [this.onReconnect]);

  bool _isConnectionError(Object e) {
    final s = e.toString().toLowerCase();
    return s.contains('closing down') ||
        s.contains('connection closed') ||
        s.contains('connection is closing') ||
        s.contains('closed') ||
        s.contains('socketexception') ||
        s.contains('broken pipe') ||
        s.contains('connection reset') ||
        s.contains('57p01') ||
        s.contains('57p02') ||
        s.contains('57p03') ||
        s.contains('clientexception') ||
        s.contains('severity.error connection');
  }

  Future<Result> _executeWithRetry(Sql sql) async {
    try {
      return await session.execute(
        sql,
        queryMode: QueryMode.simple,
      );
    } catch (e) {
      if (_isConnectionError(e) && onReconnect != null) {
        try {
          final newSession = await onReconnect!();
          session = newSession;
          return await session.execute(
            sql,
            queryMode: QueryMode.simple,
          );
        } catch (_) {
          rethrow;
        }
      }
      rethrow;
    }
  }

  String _formatLiteral(Object? value) {
    if (value == null) {
      return 'NULL';
    } else if (value is bool) {
      return value ? '1' : '0';
    } else if (value is num) {
      return value.toString();
    } else if (value is DateTime) {
      return "'${value.toIso8601String()}'";
    } else if (value is String) {
      return "'${value.replaceAll("'", "''")}'";
    } else {
      return "'${value.toString().replaceAll("'", "''")}'";
    }
  }

  String _inlineSql(String sql, [List<Object?>? arguments]) {
    if (arguments == null || arguments.isEmpty) return sql;
    int index = 0;
    return sql.replaceAllMapped(RegExp(r'\?'), (match) {
      if (index < arguments.length) {
        return _formatLiteral(arguments[index++]);
      }
      return match.group(0)!;
    });
  }

  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    final cleanSql = sql
        .replaceAll('INTEGER PRIMARY KEY AUTOINCREMENT', 'SERIAL PRIMARY KEY')
        .replaceAll('AUTOINCREMENT', 'SERIAL');
    final finalSql = _inlineSql(cleanSql, arguments);
    await _executeWithRetry(Sql(finalSql));
  }

  Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<Object?>? arguments]) async {
    final finalSql = _inlineSql(sql, arguments);
    final result = await _executeWithRetry(Sql(finalSql));
    return result.map((r) => r.toColumnMap()).toList();
  }

  Future<List<Map<String, dynamic>>> query(
    String table, {
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final cols = columns != null && columns.isNotEmpty ? columns.join(', ') : '*';
    var sql = 'SELECT $cols FROM $table';
    if (where != null) {
      sql += ' WHERE $where';
    }
    if (orderBy != null) {
      sql += ' ORDER BY $orderBy';
    }
    if (limit != null) {
      sql += ' LIMIT $limit';
    }
    if (offset != null) {
      sql += ' OFFSET $offset';
    }
    return rawQuery(sql, whereArgs);
  }

  Future<int> insert(String table, Map<String, Object?> values) async {
    if (values.isEmpty) return 0;
    final columnsList = values.keys.join(', ');
    final valList = values.values.map(_formatLiteral).join(', ');
    final sql = 'INSERT INTO $table ($columnsList) VALUES ($valList) RETURNING id';
    
    final result = await _executeWithRetry(Sql(sql));
    if (result.isNotEmpty && result.first.isNotEmpty) {
      final firstVal = result.first[0];
      if (firstVal is int) return firstVal;
      return int.tryParse(firstVal.toString()) ?? 0;
    }
    return 0;
  }

  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    if (values.isEmpty) return 0;
    
    final setClause = values.entries.map((e) => '${e.key} = ${_formatLiteral(e.value)}').join(', ');
    var sql = 'UPDATE $table SET $setClause';
    if (where != null) {
      sql += ' WHERE ${_inlineSql(where, whereArgs)}';
    }
    
    final result = await _executeWithRetry(Sql(sql));
    return result.affectedRows;
  }

  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) async {
    var sql = 'DELETE FROM $table';
    if (where != null) {
      sql += ' WHERE ${_inlineSql(where, whereArgs)}';
    }
    final result = await _executeWithRetry(Sql(sql));
    return result.affectedRows;
  }
}

class PgDatabase extends PgExecutor {
  Connection conn;
  PgDatabase(this.conn, [Future<Session> Function()? onReconnect])
      : super(conn, onReconnect);

  Future<T> transaction<T>(Future<T> Function(PgExecutor txn) action) async {
    return await conn.runTx((ctx) async {
      return await action(PgExecutor(ctx));
    });
  }
}
