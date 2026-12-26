class AdminProfitModel {
  final double netWithdrawableProfit; // Clean profit ready for withdrawal
  final double totalEsimProfit;       // From markup on eSIM packages
  final double totalSmsProfit;        // From markup on SMS OTP verifications
  final double totalNumberProfit;     // From monthly markup on virtual numbers
  final double totalPlatformFees;     // From 1.5% withdrawal fees collected
  final double customerEscrowBalance; // Total funds in customer wallets (NOT admin money)
  final double totalGrossRevenue;     // All completed customer purchases
  final double totalSupplierCosts;    // Cost paid to suppliers (eSIM Access, Telnyx, Hero-SMS, 5SIM)
  final double totalWithdrawnProfit;  // Past profit withdrawals by admin

  const AdminProfitModel({
    required this.netWithdrawableProfit,
    required this.totalEsimProfit,
    required this.totalSmsProfit,
    required this.totalNumberProfit,
    required this.totalPlatformFees,
    required this.customerEscrowBalance,
    required this.totalGrossRevenue,
    required this.totalSupplierCosts,
    required this.totalWithdrawnProfit,
  });

  double get profitMarginPercentage =>
      totalGrossRevenue > 0
          ? (((netWithdrawableProfit + totalWithdrawnProfit) / totalGrossRevenue) * 100)
          : 0.0;
}

