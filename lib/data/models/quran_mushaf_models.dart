import 'dart:math' as math;

/// Data models for the page-based ("mushaf") Quran reader.
///
/// Kept separate from your existing `quran_page_model.dart` (used by the
/// continuous surah-by-surah reader) on purpose, so this feature drops into
/// an existing project without touching or depending on whatever shape
/// your current models already have.

// ---------------------------------------------------------------------
// Ayah
// ---------------------------------------------------------------------

/// One ayah as it appears on a mushaf page.
class MushafAyah {
  final int surahNumber;
  final String surahNameArabic;
  final String surahNameEnglish;
  final int numberInSurah;
  final int globalAyahNumber;
  final String text;
  final String? translation;
  final int juz;
  final int page;
  final bool isSurahStart;

  const MushafAyah({
    required this.surahNumber,
    required this.surahNameArabic,
    required this.surahNameEnglish,
    required this.numberInSurah,
    required this.globalAyahNumber,
    required this.text,
    required this.juz,
    required this.page,
    required this.isSurahStart,
    this.translation,
  });

  factory MushafAyah.fromAlQuranCloudJson(Map<String, dynamic> json) {
    final surah = json['surah'] as Map<String, dynamic>? ?? const {};
    final numberInSurah = json['numberInSurah'] as int? ?? 0;
    return MushafAyah(
      surahNumber: surah['number'] as int? ?? 0,
      surahNameArabic: surah['name'] as String? ?? '',
      surahNameEnglish: surah['englishName'] as String? ?? '',
      numberInSurah: numberInSurah,
      globalAyahNumber: json['number'] as int? ?? 0,
      text: json['text'] as String? ?? '',
      juz: json['juz'] as int? ?? 0,
      page: json['page'] as int? ?? 0,
      isSurahStart: numberInSurah == 1,
    );
  }

  MushafAyah copyWithTranslation(String? value) => MushafAyah(
    surahNumber: surahNumber,
    surahNameArabic: surahNameArabic,
    surahNameEnglish: surahNameEnglish,
    numberInSurah: numberInSurah,
    globalAyahNumber: globalAyahNumber,
    text: text,
    juz: juz,
    page: page,
    isSurahStart: isSurahStart,
    translation: value,
  );
}

// ---------------------------------------------------------------------
// Lines / Page
// ---------------------------------------------------------------------

enum MushafLineKind { surahBanner, bismillah, text, blank }

/// Reading color theme for the mushaf pages.
enum MushafReadingTheme { light, sepia, night }

class MushafLineSegment {
  final MushafAyah ayah;
  final String words;
  final bool endsAyahHere;

  const MushafLineSegment({
    required this.ayah,
    required this.words,
    required this.endsAyahHere,
  });
}

class MushafLine {
  final MushafLineKind kind;
  final List<MushafLineSegment> segments;
  final String? bannerText;

  /// true → draw centred instead of stretched (last line of a surah).
  final bool centered;

  const MushafLine.text(this.segments, {this.centered = false})
      : kind = MushafLineKind.text,
        bannerText = null;

  const MushafLine.banner(this.bannerText)
      : kind = MushafLineKind.surahBanner,
        segments = const [],
        centered = false;

  const MushafLine.bismillah()
      : kind = MushafLineKind.bismillah,
        segments = const [],
        bannerText = null,
        centered = true;

  const MushafLine.blank()
      : kind = MushafLineKind.blank,
        segments = const [],
        bannerText = null,
        centered = false;
}

// ---------------------------------------------------------------------
// Lines / Page
// ---------------------------------------------------------------------

/// A fully laid-out mushaf page. Normal pages have exactly [linesPerPage]
/// lines; the first two pages of the Madani mushaf (Al-Fatihah and the
/// opening of Al-Baqarah) have only [shortPageLines].
class MushafPage {
  static const int linesPerPage = 15;
  static const int shortPageLines = 8;
  static const int totalPages = 604;

  /// Number of printed lines on [pageNumber].
  static int linesFor(int pageNumber) =>
      (pageNumber == 1 || pageNumber == 2) ? shortPageLines : linesPerPage;

  final int pageNumber;
  final int juzNumber;
  final List<MushafAyah> ayahs;
  final List<MushafLine> lines;

  const MushafPage({
    required this.pageNumber,
    required this.juzNumber,
    required this.ayahs,
    required this.lines,
  });
}

// ---------------------------------------------------------------------
// Layout algorithm
// ---------------------------------------------------------------------

class _Token {
  final MushafAyah ayah;
  final String word;
  final int weight; // visual width ≈ number of base letters
  bool isAyahEnd;
  _Token({required this.ayah, required this.word, this.isAyahEnd = false})
      : weight = _letterWeight(word);
}

final RegExp _diacritics = RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]');
int _letterWeight(String w) => math.max(1, w.replaceAll(_diacritics, '').length) + 1;

enum _BlockKind { words, banner, bismillah }

class _Block {
  final _BlockKind kind;
  final List<_Token> tokens;
  final String? bannerText;

  /// A words-block that finishes a surah (the last line is shorter + centred).
  bool endsSurah = false;

  _Block.words(this.tokens)
      : kind = _BlockKind.words,
        bannerText = null;
  _Block.banner(this.bannerText)
      : kind = _BlockKind.banner,
        tokens = const [];
  _Block.bismillah()
      : kind = _BlockKind.bismillah,
        tokens = const [],
        bannerText = null;

  int get weight => tokens.fold<int>(0, (s, t) => s + t.weight);
}

/// Arabic with every mark removed and the letter variants unified, so the
/// Bismillah is recognised whatever Unicode spelling the API uses.
String _plainArabic(String w) => w
    .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u200C-\u200F\uFEFF]'), '')
    .replaceAll('\u0671', '\u0627') // alef wasla -> alef
    .replaceAll('\u0622', '\u0627')
    .replaceAll('\u0649', '\u064A');

const String _basmalahPlain = 'بسم الله الرحمن الرحيم';

/// If [text] starts with the Bismillah (any spelling), returns the text
/// WITHOUT it; otherwise returns null.
String? _stripBasmalah(String text) {
  final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.length < 4) return null;
  final head = words.take(4).map(_plainArabic).join(' ');
  if (head != _basmalahPlain) return null;
  return words.skip(4).join(' ');
}

bool _isKnownSurahEnd(MushafAyah a) =>
    (a.surahNumber == 1 && a.numberInSurah == 7) ||
        (a.surahNumber == 114 && a.numberInSurah == 6);

/// Splits the ayahs of one mushaf page into exactly
/// `MushafPage.linesFor(page)` lines (8 for pages 1–2, otherwise 15).
///
/// Page *boundaries* are exact (they come from the API). Line breaks inside
/// a page are balanced by visual width (letter count), so all lines come out
/// about equally wide; the last line of a surah is made shorter and centred,
/// like in print. Surah banners and the Bismillah get their own line.
List<MushafLine> layOutPageLines(List<MushafAyah> ayahs) {
  final lineCount = MushafPage.linesFor(ayahs.isEmpty ? 0 : ayahs.first.page);
  if (ayahs.isEmpty) {
    return List.generate(lineCount, (_) => const MushafLine.blank());
  }

  // 1) Split the page into blocks: banner / bismillah / runs of words.
  final blocks = <_Block>[];
  List<_Token> currentRun = [];

  void flushRun() {
    if (currentRun.isNotEmpty) {
      blocks.add(_Block.words(currentRun));
      currentRun = [];
    }
  }

  for (final ayah in ayahs) {
    String text = ayah.text.trim();

    if (ayah.isSurahStart) {
      flushRun();
      blocks.add(_Block.banner(ayah.surahNameEnglish));

      if (ayah.surahNumber != 9) {
        if (ayah.surahNumber == 1) {
          // Ayah 1 of Al-Fatihah *is* the Bismillah.
          blocks.add(_Block.bismillah());
          text = '';
        } else {
          final rest = _stripBasmalah(text);
          if (rest != null) {
            blocks.add(_Block.bismillah());
            text = rest;
          }
        }
      }
    }

    if (text.isEmpty) continue;
    for (final w in text.split(RegExp(r'\s+'))) {
      if (w.isEmpty) continue;
      currentRun.add(_Token(ayah: ayah, word: w));
    }
    if (currentRun.isNotEmpty) currentRun.last.isAyahEnd = true;
  }
  flushRun();

  // 2) Which word-blocks finish a surah?
  for (int i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    if (b.kind != _BlockKind.words) continue;
    final next = i + 1 < blocks.length ? blocks[i + 1] : null;
    if ((next != null && next.kind == _BlockKind.banner) ||
        (next == null && _isKnownSurahEnd(b.tokens.last.ayah))) {
      b.endsSurah = true;
    }
  }

  // 3) Share the free lines between the word blocks (largest remainder).
  final forced = blocks.where((b) => b.kind != _BlockKind.words).length;
  final wordBlocks = blocks.where((b) => b.kind == _BlockKind.words).toList();
  final available = (lineCount - forced).clamp(wordBlocks.isEmpty ? 0 : 1, lineCount);
  final alloc = _allocateLines(wordBlocks, available);

  // 4) Build the lines.
  final lines = <MushafLine>[];
  int wb = 0;
  for (final block in blocks) {
    if (block.kind == _BlockKind.banner) {
      lines.add(MushafLine.banner(block.bannerText));
    } else if (block.kind == _BlockKind.bismillah) {
      lines.add(const MushafLine.bismillah());
    } else {
      final parts = _partition(block.tokens, alloc[wb++], shortLast: block.endsSurah);
      for (int p = 0; p < parts.length; p++) {
        final isLast = p == parts.length - 1;
        lines.add(MushafLine.text(
          _toSegments(parts[p]),
          centered: block.endsSurah && isLast && parts.length > 1,
        ));
      }
    }
  }

  // 5) Pad (rare) or merge overflow (rare) so the count is exact.
  while (lines.length < lineCount) {
    lines.add(const MushafLine.blank());
  }
  if (lines.length > lineCount) {
    final overflow = lines.sublist(lineCount - 1);
    final merged = overflow.expand((l) => l.segments).toList();
    lines.removeRange(lineCount - 1, lines.length);
    lines.add(MushafLine.text(merged));
  }
  return lines;
}

/// Gives every word block at least one line and distributes the rest by
/// width. A block never gets more lines than it has words.
List<int> _allocateLines(List<_Block> blocks, int total) {
  final n = blocks.length;
  if (n == 0) return const [];
  final alloc = List<int>.filled(n, 1);
  int left = total - n;
  final sum = blocks.fold<int>(0, (s, b) => s + b.weight);
  if (left <= 0 || sum == 0) return alloc;

  final ideal = [for (final b in blocks) b.weight / sum * total];
  while (left > 0) {
    int best = -1;
    double bestGap = -1e9;
    for (int i = 0; i < n; i++) {
      if (alloc[i] >= blocks[i].tokens.length) continue;
      final gap = ideal[i] - alloc[i];
      if (gap > bestGap) {
        bestGap = gap;
        best = i;
      }
    }
    if (best == -1) break;
    alloc[best]++;
    left--;
  }
  return alloc;
}

/// Cuts [tokens] into [lines] groups of about equal visual width.
/// With [shortLast] the final group gets ~60 % of a normal line.
List<List<_Token>> _partition(List<_Token> tokens, int lines, {bool shortLast = false}) {
  lines = lines.clamp(1, tokens.length);
  final weights = List<double>.filled(lines, 1.0);
  if (shortLast && lines >= 2) weights[lines - 1] = 0.6;
  final totalW = weights.fold<double>(0, (a, b) => a + b);
  final totalChars = tokens.fold<int>(0, (s, t) => s + t.weight);

  final out = <List<_Token>>[];
  int i = 0;
  int cumChars = 0;
  double cumW = 0;
  for (int l = 0; l < lines; l++) {
    cumW += weights[l];
    final start = i;
    if (l == lines - 1) {
      i = tokens.length;
    } else {
      final target = cumW / totalW * totalChars;
      final remainingLines = lines - l - 1;
      while (i < tokens.length - remainingLines &&
          cumChars + tokens[i].weight / 2 <= target) {
        cumChars += tokens[i].weight;
        i++;
      }
      if (i == start) {
        cumChars += tokens[i].weight;
        i++;
      }
    }
    out.add(tokens.sublist(start, i));
  }
  return out;
}

List<MushafLineSegment> _toSegments(List<_Token> tokens) {
  final segments = <MushafLineSegment>[];
  MushafAyah? currentAyah;
  final buffer = <String>[];
  bool endsHere = false;

  void flush() {
    if (currentAyah != null && buffer.isNotEmpty) {
      segments.add(MushafLineSegment(
          ayah: currentAyah!, words: buffer.join(' '), endsAyahHere: endsHere));
    }
    buffer.clear();
    endsHere = false;
  }

  for (final t in tokens) {
    if (currentAyah != null && t.ayah.globalAyahNumber != currentAyah!.globalAyahNumber) {
      flush();
    }
    currentAyah = t.ayah;
    buffer.add(t.word);
    if (t.isAyahEnd) endsHere = true;
  }
  flush();
  return segments;
}

// ---------------------------------------------------------------------
// Static reference data
// ---------------------------------------------------------------------

/// Standard juz-start pages for the 604-page Madani mushaf. Used as an
/// instant offline picker list; `QuranMushafService.fetchJuzStartPage`
/// confirms the true value for the active edition over the network and
/// falls back to this list if that call fails.
const List<int> standardJuzStartPages = [
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182, //
  201, 222, 242, 262, 282, 302, 322, 342, 362, 382, //
  402, 422, 442, 462, 482, 502, 522, 542, 562, 582, //
];

class SurahNameEntry {
  final int number;
  final String arabic;
  final String english;
  const SurahNameEntry(this.number, this.arabic, this.english);
}

/// The 114 surah names, for instant display in the surah picker before
/// that surah's page data has been fetched.
const List<SurahNameEntry> quranSurahNames = [
  SurahNameEntry(1, 'الفاتحة', 'Al-Fatihah'),
  SurahNameEntry(2, 'البقرة', 'Al-Baqarah'),
  SurahNameEntry(3, 'آل عمران', 'Aali Imran'),
  SurahNameEntry(4, 'النساء', 'An-Nisa'),
  SurahNameEntry(5, 'المائدة', "Al-Ma'idah"),
  SurahNameEntry(6, 'الأنعام', "Al-An'am"),
  SurahNameEntry(7, 'الأعراف', "Al-A'raf"),
  SurahNameEntry(8, 'الأنفال', 'Al-Anfal'),
  SurahNameEntry(9, 'التوبة', 'At-Tawbah'),
  SurahNameEntry(10, 'يونس', 'Yunus'),
  SurahNameEntry(11, 'هود', 'Hud'),
  SurahNameEntry(12, 'يوسف', 'Yusuf'),
  SurahNameEntry(13, 'الرعد', "Ar-Ra'd"),
  SurahNameEntry(14, 'ابراهيم', 'Ibrahim'),
  SurahNameEntry(15, 'الحجر', 'Al-Hijr'),
  SurahNameEntry(16, 'النحل', 'An-Nahl'),
  SurahNameEntry(17, 'الإسراء', 'Al-Isra'),
  SurahNameEntry(18, 'الكهف', 'Al-Kahf'),
  SurahNameEntry(19, 'مريم', 'Maryam'),
  SurahNameEntry(20, 'طه', 'Taha'),
  SurahNameEntry(21, 'الأنبياء', 'Al-Anbiya'),
  SurahNameEntry(22, 'الحج', 'Al-Hajj'),
  SurahNameEntry(23, 'المؤمنون', "Al-Mu'minun"),
  SurahNameEntry(24, 'النور', 'An-Nur'),
  SurahNameEntry(25, 'الفرقان', 'Al-Furqan'),
  SurahNameEntry(26, 'الشعراء', "Ash-Shu'ara"),
  SurahNameEntry(27, 'النمل', 'An-Naml'),
  SurahNameEntry(28, 'القصص', 'Al-Qasas'),
  SurahNameEntry(29, 'العنكبوت', 'Al-Ankabut'),
  SurahNameEntry(30, 'الروم', 'Ar-Rum'),
  SurahNameEntry(31, 'لقمان', 'Luqman'),
  SurahNameEntry(32, 'السجدة', 'As-Sajdah'),
  SurahNameEntry(33, 'الأحزاب', 'Al-Ahzab'),
  SurahNameEntry(34, 'سبأ', 'Saba'),
  SurahNameEntry(35, 'فاطر', 'Fatir'),
  SurahNameEntry(36, 'يس', 'Ya-Sin'),
  SurahNameEntry(37, 'الصافات', 'As-Saffat'),
  SurahNameEntry(38, 'ص', 'Sad'),
  SurahNameEntry(39, 'الزمر', 'Az-Zumar'),
  SurahNameEntry(40, 'غافر', 'Ghafir'),
  SurahNameEntry(41, 'فصلت', 'Fussilat'),
  SurahNameEntry(42, 'الشورى', 'Ash-Shuraa'),
  SurahNameEntry(43, 'الزخرف', 'Az-Zukhruf'),
  SurahNameEntry(44, 'الدخان', 'Ad-Dukhan'),
  SurahNameEntry(45, 'الجاثية', 'Al-Jathiyah'),
  SurahNameEntry(46, 'الأحقاف', 'Al-Ahqaf'),
  SurahNameEntry(47, 'محمد', 'Muhammad'),
  SurahNameEntry(48, 'الفتح', 'Al-Fath'),
  SurahNameEntry(49, 'الحجرات', 'Al-Hujurat'),
  SurahNameEntry(50, 'ق', 'Qaf'),
  SurahNameEntry(51, 'الذاريات', 'Adh-Dhariyat'),
  SurahNameEntry(52, 'الطور', 'At-Tur'),
  SurahNameEntry(53, 'النجم', 'An-Najm'),
  SurahNameEntry(54, 'القمر', 'Al-Qamar'),
  SurahNameEntry(55, 'الرحمن', 'Ar-Rahman'),
  SurahNameEntry(56, 'الواقعة', "Al-Waqi'ah"),
  SurahNameEntry(57, 'الحديد', 'Al-Hadid'),
  SurahNameEntry(58, 'المجادلة', 'Al-Mujadilah'),
  SurahNameEntry(59, 'الحشر', 'Al-Hashr'),
  SurahNameEntry(60, 'الممتحنة', 'Al-Mumtahanah'),
  SurahNameEntry(61, 'الصف', 'As-Saff'),
  SurahNameEntry(62, 'الجمعة', "Al-Jumu'ah"),
  SurahNameEntry(63, 'المنافقون', 'Al-Munafiqun'),
  SurahNameEntry(64, 'التغابن', 'At-Taghabun'),
  SurahNameEntry(65, 'الطلاق', 'At-Talaq'),
  SurahNameEntry(66, 'التحريم', 'At-Tahrim'),
  SurahNameEntry(67, 'الملك', 'Al-Mulk'),
  SurahNameEntry(68, 'القلم', 'Al-Qalam'),
  SurahNameEntry(69, 'الحاقة', 'Al-Haqqah'),
  SurahNameEntry(70, 'المعارج', "Al-Ma'arij"),
  SurahNameEntry(71, 'نوح', 'Nuh'),
  SurahNameEntry(72, 'الجن', 'Al-Jinn'),
  SurahNameEntry(73, 'المزمل', 'Al-Muzzammil'),
  SurahNameEntry(74, 'المدثر', 'Al-Muddaththir'),
  SurahNameEntry(75, 'القيامة', 'Al-Qiyamah'),
  SurahNameEntry(76, 'الانسان', 'Al-Insan'),
  SurahNameEntry(77, 'المرسلات', 'Al-Mursalat'),
  SurahNameEntry(78, 'النبأ', 'An-Naba'),
  SurahNameEntry(79, 'النازعات', "An-Nazi'at"),
  SurahNameEntry(80, 'عبس', 'Abasa'),
  SurahNameEntry(81, 'التكوير', 'At-Takwir'),
  SurahNameEntry(82, 'الإنفطار', 'Al-Infitar'),
  SurahNameEntry(83, 'المطففين', 'Al-Mutaffifin'),
  SurahNameEntry(84, 'الإنشقاق', 'Al-Inshiqaq'),
  SurahNameEntry(85, 'البروج', 'Al-Buruj'),
  SurahNameEntry(86, 'الطارق', 'At-Tariq'),
  SurahNameEntry(87, 'الأعلى', "Al-A'la"),
  SurahNameEntry(88, 'الغاشية', 'Al-Ghashiyah'),
  SurahNameEntry(89, 'الفجر', 'Al-Fajr'),
  SurahNameEntry(90, 'البلد', 'Al-Balad'),
  SurahNameEntry(91, 'الشمس', 'Ash-Shams'),
  SurahNameEntry(92, 'الليل', 'Al-Layl'),
  SurahNameEntry(93, 'الضحى', 'Ad-Duhaa'),
  SurahNameEntry(94, 'الشرح', 'Ash-Sharh'),
  SurahNameEntry(95, 'التين', 'At-Tin'),
  SurahNameEntry(96, 'العلق', 'Al-Alaq'),
  SurahNameEntry(97, 'القدر', 'Al-Qadr'),
  SurahNameEntry(98, 'البينة', 'Al-Bayyinah'),
  SurahNameEntry(99, 'الزلزلة', 'Az-Zalzalah'),
  SurahNameEntry(100, 'العاديات', 'Al-Adiyat'),
  SurahNameEntry(101, 'القارعة', "Al-Qari'ah"),
  SurahNameEntry(102, 'التكاثر', 'At-Takathur'),
  SurahNameEntry(103, 'العصر', 'Al-Asr'),
  SurahNameEntry(104, 'الهمزة', 'Al-Humazah'),
  SurahNameEntry(105, 'الفيل', 'Al-Fil'),
  SurahNameEntry(106, 'قريش', 'Quraysh'),
  SurahNameEntry(107, 'الماعون', "Al-Ma'un"),
  SurahNameEntry(108, 'الكوثر', 'Al-Kawthar'),
  SurahNameEntry(109, 'الكافرون', 'Al-Kafirun'),
  SurahNameEntry(110, 'النصر', 'An-Nasr'),
  SurahNameEntry(111, 'المسد', 'Al-Masad'),
  SurahNameEntry(112, 'الإخلاص', 'Al-Ikhlas'),
  SurahNameEntry(113, 'الفلق', 'Al-Falaq'),
  SurahNameEntry(114, 'الناس', 'An-Nas'),
];

class MushafTranslationOption {
  final String identifier;
  final String displayName;
  const MushafTranslationOption(this.identifier, this.displayName);
}

const List<MushafTranslationOption> mushafAvailableTranslations = [
  MushafTranslationOption('en.sahih', 'English — Saheeh International'),
  MushafTranslationOption('ur.jalandhry', 'Urdu — Jalandhry'),
  MushafTranslationOption('id.indonesian', 'Indonesian — Kemenag'),
  MushafTranslationOption('fr.hamidullah', 'French — Hamidullah'),
];