/// Who is handling an order, kept in its own `OrderAssignments` sheet.
///
/// It deliberately lives OUTSIDE the `Orders` sheet: older builds of the app
/// that are still installed from the stores treat any change to the Orders
/// header row as "stale" and rewrite the whole sheet. A separate sheet is
/// invisible to them, so rolling this feature out can never disturb orders.
class OrderAssignment {
  final String orderId;

  /// Username of the salesperson handling the order. Empty = handled by the
  /// store owner / not assigned to any salesperson.
  final String salesUsername;
  final String assignedAt;

  /// 'self' (salesperson took it) or 'admin' (owner assigned it).
  final String assignedBy;

  /// Set when the order was approved (= the sale was made).
  final String approvedAt;
  final String approvedBy;

  const OrderAssignment({
    required this.orderId,
    this.salesUsername = '',
    this.assignedAt = '',
    this.assignedBy = '',
    this.approvedAt = '',
    this.approvedBy = '',
  });

  bool get isAssigned => salesUsername.trim().isNotEmpty;

  OrderAssignment copyWith({
    String? salesUsername,
    String? assignedAt,
    String? assignedBy,
    String? approvedAt,
    String? approvedBy,
  }) {
    return OrderAssignment(
      orderId: orderId,
      salesUsername: salesUsername ?? this.salesUsername,
      assignedAt: assignedAt ?? this.assignedAt,
      assignedBy: assignedBy ?? this.assignedBy,
      approvedAt: approvedAt ?? this.approvedAt,
      approvedBy: approvedBy ?? this.approvedBy,
    );
  }

  List<dynamic> toRow() => [
        orderId,
        salesUsername,
        assignedAt,
        assignedBy,
        approvedAt,
        approvedBy,
      ];
}
