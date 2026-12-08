import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/advanced_models.dart';
import '../../domain/models/finance_models.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'munim_ai.db');
    _db = await openDatabase(
      path,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS merchant_category_rules (
        merchant_key TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS wealth_items (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        kind TEXT NOT NULL,
        invested_amount REAL NOT NULL,
        current_value REAL NOT NULL,
        annual_rate REAL NOT NULL DEFAULT 0,
        start_date INTEGER NOT NULL,
        maturity_date INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS debt_items (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        balance REAL NOT NULL,
        apr_percent REAL NOT NULL,
        min_monthly_payment REAL NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pro_invoices (
        id TEXT PRIMARY KEY,
        invoice_number TEXT NOT NULL,
        client_name TEXT NOT NULL,
        client_phone TEXT NOT NULL DEFAULT '',
        subtotal REAL NOT NULL,
        gst_percent REAL NOT NULL DEFAULT 18,
        tds_percent REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'unpaid',
        due_date INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS asset_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        purchase_cost REAL NOT NULL,
        depreciation_rate REAL NOT NULL,
        purchase_date INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE accounts ADD COLUMN credit_limit REAL NOT NULL DEFAULT 0',
      );
      await db.execute(
        "ALTER TABLE accounts ADD COLUMN account_details TEXT NOT NULL DEFAULT ''",
      );
      await db.execute('''
        CREATE TABLE IF NOT EXISTS local_notifications (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          body TEXT NOT NULL,
          target_audience TEXT NOT NULL DEFAULT 'all',
          target_user_id TEXT,
          created_at INTEGER NOT NULL,
          is_read INTEGER NOT NULL DEFAULT 0
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN is_transfer INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN transfer_account_id TEXT',
      );
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN is_business INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        "ALTER TABLE transactions ADD COLUMN tax_tag TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE transactions ADD COLUMN ledger_scope TEXT NOT NULL DEFAULT 'personal'",
      );
      await _createV3Tables(db);
    }
    if (oldVersion < 4) {
      await db.execute(
        "ALTER TABLE transactions ADD COLUMN source TEXT NOT NULL DEFAULT 'user'",
      );
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        initial_balance REAL NOT NULL,
        color_value INTEGER NOT NULL,
        icon_name TEXT NOT NULL,
        credit_limit REAL NOT NULL DEFAULT 0,
        account_details TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon_code INTEGER NOT NULL,
        color_value INTEGER NOT NULL,
        is_custom INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        category_id TEXT NOT NULL,
        account_id TEXT NOT NULL,
        note TEXT,
        merchant TEXT,
        date INTEGER NOT NULL,
        payment_mode TEXT NOT NULL,
        recurring_interval TEXT NOT NULL DEFAULT 'none',
        receipt_path TEXT,
        created_at INTEGER NOT NULL,
        is_transfer INTEGER NOT NULL DEFAULT 0,
        transfer_account_id TEXT,
        is_business INTEGER NOT NULL DEFAULT 0,
        tax_tag TEXT NOT NULL DEFAULT '',
        ledger_scope TEXT NOT NULL DEFAULT 'personal',
        source TEXT NOT NULL DEFAULT 'user'
      )
    ''');

    await db.execute('''
      CREATE TABLE budgets (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        month_key TEXT NOT NULL,
        limit_amount REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE goals (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        target_amount REAL NOT NULL,
        saved_amount REAL NOT NULL,
        target_date INTEGER NOT NULL,
        monthly_contribution REAL NOT NULL,
        color_value INTEGER NOT NULL,
        icon_code INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE recurring_rules (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        category_id TEXT NOT NULL,
        account_id TEXT NOT NULL,
        payment_mode TEXT NOT NULL,
        interval TEXT NOT NULL,
        next_due_date INTEGER NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE ai_messages (
        id TEXT PRIMARY KEY,
        is_user INTEGER NOT NULL,
        content TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        provider_label TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ai_memory (
        id TEXT PRIMARY KEY,
        mem_key TEXT NOT NULL,
        mem_value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE local_notifications (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        target_audience TEXT NOT NULL DEFAULT 'all',
        target_user_id TEXT,
        created_at INTEGER NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await _createV3Tables(db);
    await _seedDefaults(db);
  }

  Future<void> _seedDefaults(Database db) async {
    final defaultAccounts = [
      const AccountItem(
        id: 'acc_bank',
        name: 'Primary Bank',
        kind: 'Bank',
        initialBalance: 85000,
        colorValue: 0xFF0F9D75,
        iconName: 'bank',
        accountDetails: 'SBI Savings',
      ),
      const AccountItem(
        id: 'acc_upi',
        name: 'UPI Wallet',
        kind: 'UPI',
        initialBalance: 6500,
        colorValue: 0xFF5B5BD6,
        iconName: 'wallet',
        accountDetails: 'Primary UPI ID',
      ),
      const AccountItem(
        id: 'acc_cash',
        name: 'Cash',
        kind: 'Cash',
        initialBalance: 3200,
        colorValue: 0xFFF59E0B,
        iconName: 'cash',
        accountDetails: 'Cash in Hand',
      ),
      const AccountItem(
        id: 'acc_card',
        name: 'Credit Card',
        kind: 'Credit Card',
        initialBalance: 0,
        colorValue: 0xFFEF4444,
        iconName: 'card',
        creditLimit: 100000,
        accountDetails: 'Primary Card',
      ),
    ];

    for (final a in defaultAccounts) {
      await db.insert('accounts', a.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    final defaultCategories = [
      const CategoryItem(id: 'cat_food', name: 'Food & Dining', type: TransactionType.expense, iconCodePoint: AppIcons.food, colorValue: 0xFFEF4444),
      const CategoryItem(id: 'cat_groceries', name: 'Groceries', type: TransactionType.expense, iconCodePoint: AppIcons.groceries, colorValue: 0xFF0F9D75),
      const CategoryItem(id: 'cat_transport', name: 'Transport', type: TransactionType.expense, iconCodePoint: AppIcons.transport, colorValue: 0xFF06B6D4),
      const CategoryItem(id: 'cat_rent', name: 'Rent & Bills', type: TransactionType.expense, iconCodePoint: AppIcons.home, colorValue: 0xFF5B5BD6),
      const CategoryItem(id: 'cat_shopping', name: 'Shopping', type: TransactionType.expense, iconCodePoint: AppIcons.shopping, colorValue: 0xFFEC4899),
      const CategoryItem(id: 'cat_health', name: 'Health', type: TransactionType.expense, iconCodePoint: AppIcons.health, colorValue: 0xFF16A34A),
      const CategoryItem(id: 'cat_ent', name: 'Entertainment', type: TransactionType.expense, iconCodePoint: AppIcons.entertainment, colorValue: 0xFFF59E0B),
      const CategoryItem(id: 'cat_emi', name: 'EMI & SIP', type: TransactionType.expense, iconCodePoint: AppIcons.emi, colorValue: 0xFF8B5CF6),
      const CategoryItem(id: 'cat_edu', name: 'Education', type: TransactionType.expense, iconCodePoint: AppIcons.education, colorValue: 0xFF84CC16),
      const CategoryItem(id: 'cat_other', name: 'Other', type: TransactionType.expense, iconCodePoint: AppIcons.other, colorValue: 0xFF64748B),
      const CategoryItem(id: 'cat_salary', name: 'Salary', type: TransactionType.income, iconCodePoint: AppIcons.salary, colorValue: 0xFF16A34A),
      const CategoryItem(id: 'cat_freelance', name: 'Freelance', type: TransactionType.income, iconCodePoint: AppIcons.freelance, colorValue: 0xFF0F9D75),
      const CategoryItem(id: 'cat_invest', name: 'Investments', type: TransactionType.income, iconCodePoint: AppIcons.investment, colorValue: 0xFF5B5BD6),
    ];

    for (final c in defaultCategories) {
      await db.insert('categories', c.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> seedSampleData() async {
    final db = await database;
    final existing = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM transactions'),
    );
    if ((existing ?? 0) > 0) return;

    final now = DateTime.now();
    final currMonth = Formatters.monthKey(now);

    final sampleTxns = <TransactionItem>[
      TransactionItem(
        id: 'tx_1',
        amount: 72000,
        type: TransactionType.income,
        categoryId: 'cat_salary',
        accountId: 'acc_bank',
        note: 'Monthly Salary Credited',
        merchant: 'Employer Payroll',
        date: DateTime(now.year, now.month, 1, 10, 0),
        paymentMode: PaymentMode.bank,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_2',
        amount: 16500,
        type: TransactionType.expense,
        categoryId: 'cat_rent',
        accountId: 'acc_bank',
        note: 'Apartment Rent',
        merchant: 'Landlord',
        date: DateTime(now.year, now.month, 2, 11, 30),
        paymentMode: PaymentMode.bank,
        recurringInterval: RecurringInterval.monthly,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_3',
        amount: 8000,
        type: TransactionType.expense,
        categoryId: 'cat_emi',
        accountId: 'acc_bank',
        note: 'Nifty 50 Index SIP',
        merchant: 'Groww SIP',
        date: DateTime(now.year, now.month, 5, 9, 15),
        paymentMode: PaymentMode.bank,
        recurringInterval: RecurringInterval.monthly,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_4',
        amount: 2450,
        type: TransactionType.expense,
        categoryId: 'cat_groceries',
        accountId: 'acc_upi',
        note: 'Weekly groceries & fruits',
        merchant: 'Blinkit',
        date: now.subtract(const Duration(days: 4)),
        paymentMode: PaymentMode.upi,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_5',
        amount: 680,
        type: TransactionType.expense,
        categoryId: 'cat_food',
        accountId: 'acc_upi',
        note: 'Dinner order',
        merchant: 'Swiggy',
        date: now.subtract(const Duration(days: 3)),
        paymentMode: PaymentMode.upi,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_6',
        amount: 1450,
        type: TransactionType.expense,
        categoryId: 'cat_transport',
        accountId: 'acc_upi',
        note: 'Metro + Uber rides',
        merchant: 'Uber India',
        date: now.subtract(const Duration(days: 2)),
        paymentMode: PaymentMode.upi,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_7',
        amount: 3499,
        type: TransactionType.expense,
        categoryId: 'cat_shopping',
        accountId: 'acc_card',
        note: 'Running shoes',
        merchant: 'Amazon',
        date: now.subtract(const Duration(days: 1)),
        paymentMode: PaymentMode.card,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_8',
        amount: 649,
        type: TransactionType.expense,
        categoryId: 'cat_ent',
        accountId: 'acc_card',
        note: 'OTT Subscription',
        merchant: 'Netflix',
        date: now.subtract(const Duration(days: 5)),
        paymentMode: PaymentMode.card,
        recurringInterval: RecurringInterval.monthly,
        createdAt: now,
      ),
      TransactionItem(
        id: 'tx_9',
        amount: 12000,
        type: TransactionType.income,
        categoryId: 'cat_freelance',
        accountId: 'acc_bank',
        note: 'UI consulting milestone',
        merchant: 'Client Invoice',
        date: now.subtract(const Duration(days: 6)),
        paymentMode: PaymentMode.bank,
        createdAt: now,
      ),
      // Prior months for 6-month trend
      for (int m = 1; m <= 5; m++) ...[
        TransactionItem(
          id: 'tx_hist_inc_$m',
          amount: 70000 + (m % 2) * 5000,
          type: TransactionType.income,
          categoryId: 'cat_salary',
          accountId: 'acc_bank',
          note: 'Salary',
          merchant: 'Employer Payroll',
          date: DateTime(now.year, now.month - m, 1),
          paymentMode: PaymentMode.bank,
          createdAt: now,
        ),
        TransactionItem(
          id: 'tx_hist_exp1_$m',
          amount: 16500,
          type: TransactionType.expense,
          categoryId: 'cat_rent',
          accountId: 'acc_bank',
          note: 'Rent',
          merchant: 'Landlord',
          date: DateTime(now.year, now.month - m, 3),
          paymentMode: PaymentMode.bank,
          createdAt: now,
        ),
        TransactionItem(
          id: 'tx_hist_exp2_$m',
          amount: 14000 + m * 1500.0,
          type: TransactionType.expense,
          categoryId: 'cat_food',
          accountId: 'acc_upi',
          note: 'Monthly living & dining',
          merchant: 'Mixed',
          date: DateTime(now.year, now.month - m, 14),
          paymentMode: PaymentMode.upi,
          createdAt: now,
        ),
      ],
    ];

    for (final t in sampleTxns) {
      await db.insert('transactions', t.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final budgets = [
      BudgetItem(id: 'bud_food', categoryId: 'cat_food', monthKey: currMonth, limitAmount: 5000),
      BudgetItem(id: 'bud_groc', categoryId: 'cat_groceries', monthKey: currMonth, limitAmount: 6000),
      BudgetItem(id: 'bud_trans', categoryId: 'cat_transport', monthKey: currMonth, limitAmount: 3000),
      BudgetItem(id: 'bud_shop', categoryId: 'cat_shopping', monthKey: currMonth, limitAmount: 4000),
      BudgetItem(id: 'bud_ent', categoryId: 'cat_ent', monthKey: currMonth, limitAmount: 2000),
    ];
    for (final b in budgets) {
      await db.insert('budgets', b.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final goals = [
      GoalItem(
        id: 'goal_emerg',
        title: 'Emergency Fund (6M)',
        targetAmount: 200000,
        savedAmount: 115000,
        targetDate: DateTime(now.year + 1, now.month, 1),
        monthlyContribution: 10000,
        colorValue: 0xFF0F9D75,
        iconCodePoint: AppIcons.emergency,
      ),
      GoalItem(
        id: 'goal_trip',
        title: 'Ladakh Bike Trip',
        targetAmount: 65000,
        savedAmount: 28000,
        targetDate: DateTime(now.year, now.month + 5, 1),
        monthlyContribution: 7500,
        colorValue: 0xFF5B5BD6,
        iconCodePoint: AppIcons.flight,
      ),
    ];
    for (final g in goals) {
      await db.insert('goals', g.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final rules = [
      RecurringRule(
        id: 'rec_rent',
        title: 'Apartment Rent',
        amount: 16500,
        type: TransactionType.expense,
        categoryId: 'cat_rent',
        accountId: 'acc_bank',
        paymentMode: PaymentMode.bank,
        interval: RecurringInterval.monthly,
        nextDueDate: DateTime(now.year, now.month + 1, 2),
      ),
      RecurringRule(
        id: 'rec_sip',
        title: 'Nifty 50 Index SIP',
        amount: 8000,
        type: TransactionType.expense,
        categoryId: 'cat_emi',
        accountId: 'acc_bank',
        paymentMode: PaymentMode.bank,
        interval: RecurringInterval.monthly,
        nextDueDate: DateTime(now.year, now.month + 1, 5),
      ),
      RecurringRule(
        id: 'rec_netflix',
        title: 'Netflix Subscription',
        amount: 649,
        type: TransactionType.expense,
        categoryId: 'cat_ent',
        accountId: 'acc_card',
        paymentMode: PaymentMode.card,
        interval: RecurringInterval.monthly,
        nextDueDate: DateTime(now.year, now.month + 1, 10),
      ),
    ];
    for (final r in rules) {
      await db.insert('recurring_rules', r.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> clearAllUserTransactionsAndData() async {
    final db = await database;
    await db.delete('transactions');
    await db.delete('budgets');
    await db.delete('goals');
    await db.delete('recurring_rules');
    await db.delete('ai_messages');
  }

  // Accounts
  Future<List<AccountItem>> getAccounts() async {
    final db = await database;
    final rows = await db.query('accounts');
    return rows.map(AccountItem.fromMap).toList();
  }

  Future<void> upsertAccount(AccountItem item) async {
    final db = await database;
    await db.insert('accounts', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteAccount(String id) async {
    final db = await database;
    await db.delete('accounts', where: 'id = ?', whereArgs: [id]);
  }

  // Categories
  Future<List<CategoryItem>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'is_custom ASC, name ASC');
    return rows.map(CategoryItem.fromMap).toList();
  }

  Future<void> upsertCategory(CategoryItem item) async {
    final db = await database;
    await db.insert('categories', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCategory(String id) async {
    final db = await database;
    await db.delete('categories', where: 'id = ? AND is_custom = 1', whereArgs: [id]);
  }

  // Transactions
  Future<List<TransactionItem>> getTransactions() async {
    final db = await database;
    final rows = await db.query('transactions', orderBy: 'date DESC, created_at DESC');
    return rows.map(TransactionItem.fromMap).toList();
  }

  Future<void> upsertTransaction(TransactionItem item) async {
    final db = await database;
    await db.insert('transactions', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteTransaction(String id) async {
    final db = await database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  /// Removes only practice entries created during the interactive tour.
  Future<int> deleteTourPracticeEntries() async {
    final db = await database;
    return db.delete('transactions', where: 'source = ?', whereArgs: ['tour']);
  }

  // Budgets
  Future<List<BudgetItem>> getBudgets() async {
    final db = await database;
    final rows = await db.query('budgets');
    return rows.map(BudgetItem.fromMap).toList();
  }

  Future<void> upsertBudget(BudgetItem item) async {
    final db = await database;
    await db.insert('budgets', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteBudget(String id) async {
    final db = await database;
    await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }

  // Goals
  Future<List<GoalItem>> getGoals() async {
    final db = await database;
    final rows = await db.query('goals');
    return rows.map(GoalItem.fromMap).toList();
  }

  Future<void> upsertGoal(GoalItem item) async {
    final db = await database;
    await db.insert('goals', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteGoal(String id) async {
    final db = await database;
    await db.delete('goals', where: 'id = ?', whereArgs: [id]);
  }

  // Recurring Rules
  Future<List<RecurringRule>> getRecurringRules() async {
    final db = await database;
    final rows = await db.query('recurring_rules', orderBy: 'next_due_date ASC');
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<void> upsertRecurringRule(RecurringRule item) async {
    final db = await database;
    await db.insert('recurring_rules', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteRecurringRule(String id) async {
    final db = await database;
    await db.delete('recurring_rules', where: 'id = ?', whereArgs: [id]);
  }

  // AI Messages
  Future<List<AiChatMessage>> getAiMessages() async {
    final db = await database;
    final rows = await db.query('ai_messages', orderBy: 'timestamp ASC');
    return rows.map(AiChatMessage.fromMap).toList();
  }

  Future<void> insertAiMessage(AiChatMessage msg) async {
    final db = await database;
    await db.insert('ai_messages', msg.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearAiMessages() async {
    final db = await database;
    await db.delete('ai_messages');
  }

  // AI Memory (Pro long-term goal/preference memory)
  Future<Map<String, String>> getAiMemory() async {
    final db = await database;
    final rows = await db.query('ai_memory');
    return {for (final r in rows) r['mem_key'] as String: r['mem_value'] as String};
  }

  Future<void> saveAiMemory(String key, String value) async {
    final db = await database;
    await db.insert(
      'ai_memory',
      {
        'id': key,
        'mem_key': key,
        'mem_value': value,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Notifications cache
  Future<List<AdminNotificationItem>> getNotifications() async {
    final db = await database;
    final rows = await db.query('local_notifications', orderBy: 'created_at DESC');
    return rows.map(AdminNotificationItem.fromMap).toList();
  }

  Future<void> upsertNotifications(List<AdminNotificationItem> items) async {
    final db = await database;
    for (final item in items) {
      final existing = await db.query(
        'local_notifications',
        where: 'id = ?',
        whereArgs: [item.id],
      );
      final isRead = existing.isNotEmpty
          ? (existing.first['is_read'] as int? ?? 0)
          : (item.isRead ? 1 : 0);
      final map = item.toMap()..['is_read'] = isRead;
      await db.insert(
        'local_notifications',
        map,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> markAllNotificationsRead() async {
    final db = await database;
    await db.update('local_notifications', {'is_read': 1});
  }

  // Learned merchant -> category rules
  Future<Map<String, String>> getLearnedCategoryRules() async {
    final db = await database;
    final rows = await db.query('merchant_category_rules');
    return {
      for (final r in rows)
        (r['merchant_key'] as String): (r['category_id'] as String),
    };
  }

  Future<void> saveLearnedCategoryRule(String merchant, String categoryId) async {
    final key = merchant.trim().toLowerCase();
    if (key.length < 2) return;
    final db = await database;
    await db.insert(
      'merchant_category_rules',
      {
        'merchant_key': key,
        'category_id': categoryId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Wealth items
  Future<List<WealthItem>> getWealthItems() async {
    final db = await database;
    final rows = await db.query('wealth_items', orderBy: 'start_date DESC');
    return rows.map(WealthItem.fromMap).toList();
  }

  Future<void> upsertWealthItem(WealthItem item) async {
    final db = await database;
    await db.insert('wealth_items', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteWealthItem(String id) async {
    final db = await database;
    await db.delete('wealth_items', where: 'id = ?', whereArgs: [id]);
  }

  // Debt items
  Future<List<DebtItem>> getDebtItems() async {
    final db = await database;
    final rows = await db.query('debt_items', orderBy: 'apr_percent DESC');
    return rows.map(DebtItem.fromMap).toList();
  }

  Future<void> upsertDebtItem(DebtItem item) async {
    final db = await database;
    await db.insert('debt_items', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteDebtItem(String id) async {
    final db = await database;
    await db.delete('debt_items', where: 'id = ?', whereArgs: [id]);
  }

  // Pro Invoices
  Future<List<InvoiceItem>> getInvoices() async {
    final db = await database;
    final rows = await db.query('pro_invoices', orderBy: 'due_date ASC');
    return rows.map(InvoiceItem.fromMap).toList();
  }

  Future<void> upsertInvoice(InvoiceItem item) async {
    final db = await database;
    await db.insert('pro_invoices', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteInvoice(String id) async {
    final db = await database;
    await db.delete('pro_invoices', where: 'id = ?', whereArgs: [id]);
  }

  // Asset Register
  Future<List<AssetItem>> getAssets() async {
    final db = await database;
    final rows = await db.query('asset_items', orderBy: 'purchase_date DESC');
    return rows.map(AssetItem.fromMap).toList();
  }

  Future<void> upsertAsset(AssetItem item) async {
    final db = await database;
    await db.insert('asset_items', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteAsset(String id) async {
    final db = await database;
    await db.delete('asset_items', where: 'id = ?', whereArgs: [id]);
  }

  /// Export full local database as JSON (for user-controlled encrypted backup)
  Future<Map<String, dynamic>> exportBackupPayload() async {
    final db = await database;
    return {
      'schema_version': 3,
      'exported_at': DateTime.now().toIso8601String(),
      'accounts': await db.query('accounts'),
      'categories': await db.query('categories'),
      'transactions': await db.query('transactions'),
      'budgets': await db.query('budgets'),
      'goals': await db.query('goals'),
      'recurring_rules': await db.query('recurring_rules'),
      'ai_memory': await db.query('ai_memory'),
      'merchant_category_rules': await db.query('merchant_category_rules'),
      'wealth_items': await db.query('wealth_items'),
      'debt_items': await db.query('debt_items'),
      'pro_invoices': await db.query('pro_invoices'),
      'asset_items': await db.query('asset_items'),
    };
  }

  /// Restore local database from decrypted backup JSON payload
  Future<int> restoreBackupPayload(Map<String, dynamic> payload) async {
    final db = await database;
    int restoredCount = 0;
    await db.transaction((txn) async {
      Future<void> restoreTable(String table, String key) async {
        final rows = payload[key];
        if (rows is! List) return;
        await txn.delete(table);
        for (final row in rows) {
          if (row is Map) {
            await txn.insert(
              table,
              Map<String, Object?>.from(row),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            restoredCount++;
          }
        }
      }

      await restoreTable('accounts', 'accounts');
      await restoreTable('categories', 'categories');
      await restoreTable('transactions', 'transactions');
      await restoreTable('budgets', 'budgets');
      await restoreTable('goals', 'goals');
      await restoreTable('recurring_rules', 'recurring_rules');
      await restoreTable('ai_memory', 'ai_memory');
      await restoreTable('merchant_category_rules', 'merchant_category_rules');
      await restoreTable('wealth_items', 'wealth_items');
      await restoreTable('debt_items', 'debt_items');
      await restoreTable('pro_invoices', 'pro_invoices');
      await restoreTable('asset_items', 'asset_items');
    });
    return restoredCount;
  }
}
