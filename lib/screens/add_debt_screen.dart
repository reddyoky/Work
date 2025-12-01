import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/app_colors.dart';
import '../models/debt_model.dart';

class AddDebtScreen extends StatefulWidget {
  const AddDebtScreen({super.key});

  @override
  State<AddDebtScreen> createState() => _AddDebtScreenState();
}

class _AddDebtScreenState extends State<AddDebtScreen> {
  final _nameController = TextEditingController();
  final _principalController = TextEditingController();
  final _rateController = TextEditingController();
  final _termController = TextEditingController();
  final _dateController = TextEditingController();

  DateTime? _selectedDate;
  bool _isLoading = false;

  double _previewMonthlyPayment = 0;
  double _previewTotalDebt = 0;

  @override
  void initState() {
    super.initState();
    _principalController.addListener(_updateCalculations);
    _rateController.addListener(_updateCalculations);
    _termController.addListener(_updateCalculations);
  }

  @override
  void dispose() {
    _principalController.dispose();
    _rateController.dispose();
    _termController.dispose();
    _nameController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  double _parseMoney(String value) {
    if (value.isEmpty) return 0.0;
    String clean = value.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(clean) ?? 0.0;
  }

  double _parseRate(String value) {
    if (value.isEmpty) return 0.0;
    String clean = value.replaceAll(',', '.');
    return double.tryParse(clean) ?? 0.0;
  }

  void _updateCalculations() {
    double principal = _parseMoney(_principalController.text);
    double rate = _parseRate(_rateController.text);
    int months = int.tryParse(_termController.text) ?? 0;

    if (principal > 0 && months > 0) {
      if (rate == 0) {
        setState(() {
          _previewTotalDebt = principal;
          _previewMonthlyPayment = principal / months;
        });
        return;
      }
      double r = rate / 100;
      double val = pow(1 + r, months).toDouble();
      double monthly = principal * (r * val) / (val - 1);

      setState(() {
        _previewMonthlyPayment = monthly;
        _previewTotalDebt = monthly * months;
      });
    } else {
      setState(() {
        _previewMonthlyPayment = 0;
        _previewTotalDebt = 0;
      });
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = DateFormat(
          'd MMMM yyyy',
          'tr_TR',
        ).format(picked);
      });
    }
  }

  Future<void> _saveDebt() async {
    if (_nameController.text.isEmpty ||
        _selectedDate == null ||
        _previewTotalDebt == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Lütfen tüm alanları doldurun.")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final newDebtMap = Debt(
        id: '',
        userId: user.uid,
        name: _nameController.text.trim(),
        initialPrincipal: _parseMoney(_principalController.text),
        currentBalance: _previewTotalDebt,
        interestRate: _parseRate(_rateController.text),
        termMonths: int.parse(_termController.text),
        monthlyPayment: _previewMonthlyPayment,
        paymentDay: _selectedDate!.day,
        installmentsPaid: 0,
        startDate: _selectedDate!.millisecondsSinceEpoch,
      ).toMap();

      await FirebaseFirestore.instance.collection('debts').add(newDebtMap);

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Hata: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'tr_TR', symbol: '₺');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          "YENİ BORÇ EKLEME",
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
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppColors.textDark,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            _buildMockupInput(
              "Borç Adı",
              "Örn: Ev Kredisi",
              _nameController,
              TextInputType.text,
            ),
            const SizedBox(height: 20),
            _buildMockupInput(
              "Ana Para (Ele Geçen)",
              "Örn: 2.300.000",
              _principalController,
              const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildMockupInput(
                    "Aylık Faiz %",
                    "2.79",
                    _rateController,
                    const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: _buildMockupInput(
                    "Vade (Ay)",
                    "120",
                    _termController,
                    TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () => _selectDate(context),
              child: AbsorbPointer(
                child: _buildMockupInput(
                  "İlk Taksit Tarihi",
                  "Tarih Seçin",
                  _dateController,
                  TextInputType.none,
                  isDate: true,
                ),
              ),
            ),
            const SizedBox(height: 30),

            if (_previewTotalDebt > 0)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.primary),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Aylık Taksit:",
                          style: GoogleFonts.inter(color: AppColors.textGrey),
                        ),
                        Text(
                          currencyFormat.format(_previewMonthlyPayment),
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "TOPLAM GERİ ÖDEME:",
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          currencyFormat.format(_previewTotalDebt),
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveDebt,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        "HESAPLA VE KAYDET",
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMockupInput(
    String label,
    String hint,
    TextEditingController controller,
    TextInputType type, {
    bool isDate = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: const Color(0x08000000),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            keyboardType: type,
            readOnly: isDate,
            style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: GoogleFonts.inter(color: Colors.grey.shade400),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              border: InputBorder.none,
              suffixIcon: isDate
                  ? const Icon(Icons.calendar_today, color: AppColors.primary)
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}
