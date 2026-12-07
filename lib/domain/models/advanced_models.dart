class WealthItem {
  final String id;
  final String title;
  final String kind; // 'FD', 'RD', 'PPF', 'EPF', 'Mutual Fund', 'Stocks', 'Gold'
  final double investedAmount;
  final double currentValue;
  final double annualRatePercent;
  final DateTime startDate;
  final DateTime? maturityDate;

  const WealthItem({
    required this.id,
    required this.title,
    required this.kind,
    required this.investedAmount,
    required this.currentValue,
    this.annualRatePercent = 0,
    required this.startDate,
    this.maturityDate,
  });

  double get gain => currentValue - investedAmount;
  double get gainPercent =>
      investedAmount <= 0 ? 0 : (gain / investedAmount) * 100;

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'kind': kind,
        'invested_amount': investedAmount,
        'current_value': currentValue,
        'annual_rate': annualRatePercent,
        'start_date': startDate.millisecondsSinceEpoch,
        'maturity_date': maturityDate?.millisecondsSinceEpoch,
      };

  factory WealthItem.fromMap(Map<String, dynamic> m) => WealthItem(
        id: m['id'] as String,
        title: m['title'] as String,
        kind: m['kind'] as String,
        investedAmount: (m['invested_amount'] as num).toDouble(),
        currentValue: (m['current_value'] as num).toDouble(),
        annualRatePercent: (m['annual_rate'] as num?)?.toDouble() ?? 0,
        startDate: DateTime.fromMillisecondsSinceEpoch(m['start_date'] as int),
        maturityDate: m['maturity_date'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['maturity_date'] as int)
            : null,
      );
}

class DebtItem {
  final String id;
  final String title;
  final double balance;
  final double aprPercent;
  final double minMonthlyPayment;

  const DebtItem({
    required this.id,
    required this.title,
    required this.balance,
    required this.aprPercent,
    required this.minMonthlyPayment,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'balance': balance,
        'apr_percent': aprPercent,
        'min_monthly_payment': minMonthlyPayment,
      };

  factory DebtItem.fromMap(Map<String, dynamic> m) => DebtItem(
        id: m['id'] as String,
        title: m['title'] as String,
        balance: (m['balance'] as num).toDouble(),
        aprPercent: (m['apr_percent'] as num).toDouble(),
        minMonthlyPayment: (m['min_monthly_payment'] as num).toDouble(),
      );
}

class InvoiceItem {
  final String id;
  final String invoiceNumber;
  final String clientName;
  final String clientPhone;
  final double subtotal;
  final double gstPercent;
  final double tdsPercent;
  final String status; // 'unpaid' | 'paid' | 'overdue'
  final DateTime dueDate;
  final DateTime createdAt;

  const InvoiceItem({
    required this.id,
    required this.invoiceNumber,
    required this.clientName,
    this.clientPhone = '',
    required this.subtotal,
    this.gstPercent = 18,
    this.tdsPercent = 0,
    this.status = 'unpaid',
    required this.dueDate,
    required this.createdAt,
  });

  double get gstAmount => subtotal * (gstPercent / 100);
  double get totalAmount => subtotal + gstAmount;
  double get tdsAmount => subtotal * (tdsPercent / 100);
  double get netReceivable => totalAmount - tdsAmount;

  Map<String, dynamic> toMap() => {
        'id': id,
        'invoice_number': invoiceNumber,
        'client_name': clientName,
        'client_phone': clientPhone,
        'subtotal': subtotal,
        'gst_percent': gstPercent,
        'tds_percent': tdsPercent,
        'status': status,
        'due_date': dueDate.millisecondsSinceEpoch,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory InvoiceItem.fromMap(Map<String, dynamic> m) => InvoiceItem(
        id: m['id'] as String,
        invoiceNumber: m['invoice_number'] as String,
        clientName: m['client_name'] as String,
        clientPhone: m['client_phone'] as String? ?? '',
        subtotal: (m['subtotal'] as num).toDouble(),
        gstPercent: (m['gst_percent'] as num?)?.toDouble() ?? 18,
        tdsPercent: (m['tds_percent'] as num?)?.toDouble() ?? 0,
        status: m['status'] as String? ?? 'unpaid',
        dueDate: DateTime.fromMillisecondsSinceEpoch(m['due_date'] as int),
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

class AssetItem {
  final String id;
  final String name;
  final String category; // 'Laptop', 'Vehicle', 'Machinery', 'Furniture'
  final double purchaseCost;
  final double depreciationRatePercent;
  final DateTime purchaseDate;

  const AssetItem({
    required this.id,
    required this.name,
    required this.category,
    required this.purchaseCost,
    required this.depreciationRatePercent,
    required this.purchaseDate,
  });

  double currentBookValue(DateTime asOf) {
    final years = (asOf.difference(purchaseDate).inDays / 365.25).clamp(0.0, 40.0);
    final factor = (1 - (depreciationRatePercent / 100)).clamp(0.0, 1.0);
    double val = purchaseCost;
    final fullYears = years.floor();
    for (int i = 0; i < fullYears; i++) {
      val *= factor;
    }
    return val;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'purchase_cost': purchaseCost,
        'depreciation_rate': depreciationRatePercent,
        'purchase_date': purchaseDate.millisecondsSinceEpoch,
      };

  factory AssetItem.fromMap(Map<String, dynamic> m) => AssetItem(
        id: m['id'] as String,
        name: m['name'] as String,
        category: m['category'] as String,
        purchaseCost: (m['purchase_cost'] as num).toDouble(),
        depreciationRatePercent: (m['depreciation_rate'] as num).toDouble(),
        purchaseDate: DateTime.fromMillisecondsSinceEpoch(m['purchase_date'] as int),
      );
}
