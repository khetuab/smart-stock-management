import '../models/order_assignment_model.dart';
import '../services/google_sheets_service.dart';

/// Reads / writes the `OrderAssignments` sheet (one row per order).
class OrderAssignmentRepository {
  static const String sheetName = 'OrderAssignments';
  static const List<String> headers = [
    'orderId',
    'salesUsername',
    'assignedAt',
    'assignedBy',
    'approvedAt',
    'approvedBy',
  ];

  final GoogleSheetsService _sheets = GoogleSheetsService();

  /// All assignments keyed by order id. If an order somehow has two rows
  /// (two devices raced), the FIRST row in the sheet wins — every device
  /// applies the same rule, so they always agree on the winner.
  Future<Map<String, OrderAssignment>> loadAll({bool fresh = false}) async {
    final rows = await _sheets.readSheet(sheetName, fresh: fresh);
    final result = <String, OrderAssignment>{};
    if (rows.length < 2) return result;

    final head = rows.first.map((e) => e.toString()).toList();
    int col(String name) => head.indexOf(name);
    String at(List<dynamic> row, int i) =>
        (i >= 0 && i < row.length) ? (row[i]?.toString() ?? '') : '';

    final iId = col('orderId');
    final iUser = col('salesUsername');
    final iAt = col('assignedAt');
    final iBy = col('assignedBy');
    final iAppAt = col('approvedAt');
    final iAppBy = col('approvedBy');
    if (iId == -1) return result;

    for (var r = 1; r < rows.length; r++) {
      final row = rows[r];
      final id = at(row, iId);
      if (id.isEmpty || result.containsKey(id)) continue;
      result[id] = OrderAssignment(
        orderId: id,
        salesUsername: at(row, iUser),
        assignedAt: at(row, iAt),
        assignedBy: at(row, iBy),
        approvedAt: at(row, iAppAt),
        approvedBy: at(row, iAppBy),
      );
    }
    return result;
  }

  /// Inserts or replaces the assignment row of [a.orderId].
  Future<void> save(OrderAssignment a) async {
    await _sheets.init();
    await _sheets.createSheetIfNotExists(sheetName);

    final rowIndex = await _sheets.findRowIndexById(
      sheetName: sheetName,
      idColumn: 'orderId',
      id: a.orderId,
    );
    if (rowIndex != null) {
      await _sheets.updateRow(
        sheetName: sheetName,
        rowIndex: rowIndex,
        rowData: a.toRow(),
      );
    } else {
      await _sheets.appendToSheet(
        sheetName: sheetName,
        rowData: a.toRow(),
        defaultHeaders: headers,
      );
    }
  }
}
