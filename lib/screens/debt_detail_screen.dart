import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/app_colors.dart';
import '../models/debt_model.dart';
import '../services/gemini_service.dart';

class DebtDetailScreen extends StatelessWidget {
  final String debtId;
  final GeminiService _geminiService = GeminiService();

  DebtDetailScreen({super.key, required this.debtId});

  Future<void> _toggleInstallment(
    BuildContext context,
    Debt debt,
    int index,
    bool isPaying,
  ) async {
    int newPaidCount = debt.installmentsPaid;
    if (isPaying) {
      if (index != debt.installmentsPaid) return;
      newPaidCount++;
    } else {
      if (index != debt.installmentsPaid - 1) return;
      newPaidCount--;
    }

    double totalRepayment = debt.monthlyPayment * debt.termMonths;
    double newBalance = totalRepayment - (debt.monthlyPayment * newPaidCount);
    if (newBalance < 0) newBalance = 0;

    await FirebaseFirestore.instance.collection('debts').doc(debt.id).update({
      'installmentsPaid': newPaidCount,
      'currentBalance': newBalance,
    });

    if (isPaying && context.mounted) {
      _showMotivation(context, debt.name, newPaidCount, debt.termMonths);
    }
  }

  void _showMotivation(
    BuildContext context,
    String name,
    int paid,
    int total,
  ) async {
    final message = await _geminiService.getMotivationMessage(
      name,
      paid,
      total,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Silinsin mi?"),
        content: const Text("Bu borç kaydı kalıcı olarak silinecek."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("İptal"),
          ),
          TextButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('debts')
                  .doc(debtId)
                  .delete();
              if (context.mounted) {
                Navigator.pop(context);
                Navigator.pop(context);
              }
            },
            child: const Text("Sil", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'tr_TR', symbol: '₺');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          "BORÇ DETAYI",
          style: GoogleFonts.inter(
            color: AppColors.textDark,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            onPressed: () => _confirmDelete(context),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('debts')
            .doc(debtId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(child: Text("Hata oluştu"));
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || !snapshot.data!.exists)
            return const Center(child: Text("Borç bulunamadı"));

          final debt = Debt.fromMap(
            snapshot.data!.data() as Map<String, dynamic>,
            snapshot.data!.id,
          );
          DateTime startDate = DateTime.fromMillisecondsSinceEpoch(
            debt.startDate,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x08000000),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet,
                          size: 40,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        debt.name,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Kalan Bakiye",
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: AppColors.textGrey,
                        ),
                      ),
                      Text(
                        currencyFormat.format(debt.currentBalance),
                        style: GoogleFonts.inter(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: debt.installmentsPaid / debt.termMonths,
                          minHeight: 8,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "${debt.installmentsPaid} / ${debt.termMonths} Taksit Ödendi",
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "ÖDEME PLANI",
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[600],
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: debt.termMonths,
                  itemBuilder: (context, index) {
                    bool isPaid = index < debt.installmentsPaid;
                    bool isNext = index == debt.installmentsPaid;
                    DateTime dueDate = DateTime(
                      startDate.year,
                      startDate.month + index,
                      startDate.day,
                    );
                    String dateStr = DateFormat(
                      "d MMMM yyyy",
                      "tr_TR",
                    ).format(dueDate);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: isNext
                            ? Border.all(color: AppColors.primary, width: 2)
                            : null,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0x08000000),
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isPaid
                                  ? AppColors.accent.withOpacity(0.2)
                                  : Colors.grey.shade100,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              "${index + 1}",
                              style: TextStyle(
                                color: isPaid
                                    ? AppColors.textDark
                                    : Colors.grey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dateStr,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                Text(
                                  currencyFormat.format(debt.monthlyPayment),
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppColors.textGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              if (isNext)
                                _toggleInstallment(context, debt, index, true);
                              else if (isPaid &&
                                  index == debt.installmentsPaid - 1)
                                _toggleInstallment(context, debt, index, false);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isPaid
                                    ? AppColors.accent
                                    : (isNext
                                          ? AppColors.primary
                                          : Colors.transparent),
                                borderRadius: BorderRadius.circular(8),
                                border: isPaid || isNext
                                    ? null
                                    : Border.all(color: Colors.grey.shade300),
                              ),
                              child: Icon(
                                isPaid ? Icons.check : Icons.circle_outlined,
                                color: isPaid
                                    ? Colors.black
                                    : (isNext
                                          ? Colors.white
                                          : Colors.grey.shade300),
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
