import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/debt_model.dart';

class GeminiService {
  // DİKKAT: Buraya kendi API Key'ini yapıştırdığından emin ol!
  static const String _apiKey = "AIzaSyBoqnaNf4Y3RlU5wbDY11PpFu3uJ6CmuK8";

  late final GenerativeModel _model;

  GeminiService() {
    _model = GenerativeModel(model: 'gemini-pro', apiKey: _apiKey);
  }

  Future<String> explainDebtOrder(List<Debt> debts) async {
    try {
      if (debts.isEmpty)
        return "Henüz borç eklenmemiş, bu yüzden bir sıralama yapamıyorum.";

      String debtSummary = debts
          .map(
            (d) =>
                "- ${d.name}: ${d.currentBalance} TL, Faiz: %${d.interestRate}, Vade: ${d.termMonths} Ay",
          )
          .join("\n");

      final prompt =
          """
      Aşağıdaki borç listesine bak. Bir finansal danışman gibi davran.
      Kullanıcıya bu borçları neden bu sırayla (genellikle en yüksek faizli veya en küçük bakiyeli önce) ödemesi gerektiğini
      2-3 cümleyle, samimi ve anlaşılır bir dille açıkla.
      
      Borçlar:
      $debtSummary
      """;

      final content = [Content.text(prompt)];
      final response = await _model.generateContent(content);
      return response.text ?? "Yapay zeka boş bir cevap döndürdü.";
    } catch (e) {
      // --- HATAYI BURADA YAKALIYORUZ ---
      print("🛑 GEMINI HATASI: $e"); // Konsola detaylı hata basar
      return "Bir hata oluştu. Lütfen internet bağlantını kontrol et.";
    }
  }

  Future<String> getMotivationMessage(
    String debtName,
    int paidCount,
    int totalCount,
  ) async {
    try {
      final prompt =
          """
      Kullanıcı '$debtName' borcunun $paidCount. taksidini ödedi. Toplam $totalCount taksit var.
      Ona çok kısa (tek cümlelik), esprili ve gaza getirici bir tebrik mesajı yaz.
      """;

      final content = [Content.text(prompt)];
      final response = await _model.generateContent(content);
      return response.text ?? "Harika gidiyorsun! Devam et.";
    } catch (e) {
      print("🛑 MOTİVASYON HATASI: $e");
      return "Tebrikler! Bir taksit daha bitti.";
    }
  }
}
