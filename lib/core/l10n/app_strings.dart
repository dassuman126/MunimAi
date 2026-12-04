/// Multilingual strings for MunimAI (English, Hindi, Bengali)
class AppStrings {
  final String localeCode;
  const AppStrings(this.localeCode);

  bool get isHi => localeCode == 'hi';
  bool get isBn => localeCode == 'bn';

  String get appName => 'MunimAI';

  String get navHome => isHi
      ? 'होम'
      : isBn
          ? 'হোম'
          : 'Home';

  String get navTransactions => isHi
      ? 'लेन-देन'
      : isBn
          ? 'লেনদেন'
          : 'Ledger';

  String get navBudgets => isHi
      ? 'बजट'
      : isBn
          ? 'বাজেট'
          : 'Budgets';

  String get navAi => isHi
      ? 'मुनीम AI'
      : isBn
          ? 'মুনিম AI'
          : 'Munim AI';

  String get navGoals => isHi
      ? 'लक्ष्य'
      : isBn
          ? 'লক্ষ্য'
          : 'Goals';

  String get netWorth => isHi
      ? 'कुल संपत्ति'
      : isBn
          ? 'মোট সম্পদ'
          : 'Net Worth';

  String get thisMonth => isHi
      ? 'इस महीने'
      : isBn
          ? 'এই মাসে'
          : 'This Month';

  String get income => isHi
      ? 'आय'
      : isBn
          ? 'আয়'
          : 'Income';

  String get expense => isHi
      ? 'खर्च'
      : isBn
          ? 'ব্যয়'
          : 'Expense';

  String get savings => isHi
      ? 'बचत'
      : isBn
          ? 'সঞ্চয়'
          : 'Savings';

  String get addTransaction => isHi
      ? 'लेन-देन जोड़ें'
      : isBn
          ? 'লেনদেন যোগ করুন'
          : 'Add Transaction';

  String get recentTransactions => isHi
      ? 'हाल के लेन-देन'
      : isBn
          ? 'সাম্প্রতিক লেনদেন'
          : 'Recent Transactions';

  String get categorySpend => isHi
      ? 'श्रेणी अनुसार खर्च'
      : isBn
          ? 'বিভাগ অনুযায়ী ব্যয়'
          : 'Spending by Category';

  String get sixMonthTrend => isHi
      ? '6 महीने का ट्रेंड'
      : isBn
          ? '৬ মাসের প্রবণতা'
          : '6-Month Trend';

  String get dailyHeatmap => isHi
      ? 'दैनिक खर्च हीटमैप'
      : isBn
          ? 'দৈনিক ব্যয় হিটম্যাপ'
          : 'Daily Spend Heatmap';

  String get analytics => isHi
      ? 'विश्लेषण'
      : isBn
          ? 'বিশ্লেষণ'
          : 'Analytics';

  String get settings => isHi
      ? 'सेटिंग्स'
      : isBn
          ? 'সেটিংস'
          : 'Settings';

  String get askMunim => isHi
      ? 'मुनीम AI से पूछें...'
      : isBn
          ? 'মুনিম AI-কে জিজ্ঞাসা করুন...'
          : 'Ask MunimAI about your money...';

  String get monthlyBudgets => isHi
      ? 'मासिक बजट'
      : isBn
          ? 'মাসিক বাজেট'
          : 'Monthly Budgets';

  String get financialGoals => isHi
      ? 'वित्तीय लक्ष्य'
      : isBn
          ? 'আর্থিক লক্ষ্য'
          : 'Financial Goals';

  String get recurringBills => isHi
      ? 'आवर्ती बिल और EMI'
      : isBn
          ? 'পুনরাবৃত্ত বিল ও EMI'
          : 'Recurring Bills & SIP';

  String get quickSmartAdd => isHi
      ? 'SMS / वॉयस से त्वरित जोड़ें'
      : isBn
          ? 'SMS / ভয়েস থেকে দ্রুত যোগ'
          : 'Quick Smart Parse (SMS / Voice)';

  String get save => isHi
      ? 'सहेजें'
      : isBn
          ? 'সংরক্ষণ করুন'
          : 'Save';

  String get cancel => isHi
      ? 'रद्द करें'
      : isBn
          ? 'বাতিল'
          : 'Cancel';

  String get searchHint => isHi
      ? 'नोट, श्रेणी, व्यापारी खोजें...'
      : isBn
          ? 'নোট, বিভাগ, দোকান খুঁজুন...'
          : 'Search notes, merchant, category...';
}
