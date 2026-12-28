import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:googleapis/sheets/v4.dart';
import 'package:googleapis_auth/auth_io.dart';

import '../../config/app_config.dart';
import '../../core/utils/error_helper.dart';
import 'shared_preferences_service.dart';

/// Single gateway to the Google Sheets "database".
///
/// PERFORMANCE NOTES (this class used to be the main cause of the slow start):
///  • [init] is now shared. Previously every controller that called
///    `await _sheets.init()` at launch started its OWN service-account
///    sign-in (RSA signing + token request) because the "already
///    initialised" flag only flipped after the first one finished.
///  • Identical reads that are in flight at the same time are merged into
///    one network request, and a very short (5 s) in-memory cache absorbs
///    the burst of repeated reads that happens while screens open.
///    Every write to a sheet drops that sheet's cache immediately.
///  • At most [_maxConcurrent] requests are on the wire at once, and
///    transient failures (HTTP 429 / 5xx / network blips) on READS are
///    retried with a small back-off.
///  • A copy of the public catalogue sheets (products, banners, …) is kept
///    on the device so the first screen can paint instantly on the next
///    launch while the fresh copy loads in the background.
class GoogleSheetsService {
  static final GoogleSheetsService _instance = GoogleSheetsService._internal();
  factory GoogleSheetsService() => _instance;
  GoogleSheetsService._internal();

  late SheetsApi _sheetsApi;
  bool _isInitialized = false;
  Future<void>? _initFuture;

  // ───────────────────────── tuning ─────────────────────────
  static const Duration _cacheTtl = Duration(seconds: 5);
  static const int _maxConcurrent = 3;

  /// Sheets whose last good copy is mirrored to the device for instant paint.
  static const Set<String> _persistedSheets = {
    'Products',
    'Promotions',
    'StoreInfo',
    'SocialLinks',
    'StoreLocations',
  };

  // ───────────────────────── state ─────────────────────────
  final Map<String, _CacheEntry> _cache = {};
  final Map<String, Future<List<List<dynamic>>>> _inflight = {};
  final Map<String, int> _generation = {};
  final Map<String, String> _lastPersisted = {};
  Set<String>? _knownSheets;

  int _active = 0;
  final List<Completer<void>> _waiters = [];

  // ───────────────────────── authentication ─────────────────────────

  /// Initialise the service-account client. Safe to call from many places
  /// at once — everybody awaits the same single sign-in.
  Future<void> init() async {
    if (_isInitialized) return;
    final pending = _initFuture ??= _doInit();
    try {
      await pending;
    } catch (_) {
      _initFuture = null; // allow a later retry (e.g. device was offline)
      rethrow;
    }
  }

  Future<void> _doInit() async {
    try {
      final jsonStr = await rootBundle.loadString(
        'assets/secrets/service_account.json',
      );
      final credentials = ServiceAccountCredentials.fromJson(
        jsonDecode(jsonStr) as Map<String, dynamic>,
      );
      final authClient = await clientViaServiceAccount(
        credentials,
        [SheetsApi.spreadsheetsScope],
      );
      _sheetsApi = SheetsApi(authClient);
      _isInitialized = true;
      debugPrint('Google Sheets Service initialized');
    } catch (e) {
      debugPrint('Error initializing Google Sheets Service: $e');
      throw AppException(ErrorHelper.friendly(e));
    }
  }

  // ───────────────────────── request plumbing ─────────────────────────

  /// Runs [task] while keeping at most [_maxConcurrent] requests in flight.
  Future<T> _limited<T>(Future<T> Function() task) async {
    if (_active >= _maxConcurrent) {
      final waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future; // the slot is handed over to us
    } else {
      _active++;
    }
    try {
      return await task();
    } finally {
      if (_waiters.isNotEmpty) {
        _waiters.removeAt(0).complete();
      } else {
        _active--;
      }
    }
  }

  static final RegExp _transientStatus = RegExp(r'status:\s*(429|5\d\d)');

  bool _isTransient(Object e) {
    final text = e.toString().toLowerCase();
    return _transientStatus.hasMatch(text) ||
        text.contains('socketexception') ||
        text.contains('timeoutexception') ||
        text.contains('connection reset') ||
        text.contains('connection closed') ||
        text.contains('clientexception');
  }

  /// Retries READ calls a couple of times on transient failures.
  Future<T> _withRetry<T>(Future<T> Function() call) async {
    var attempt = 0;
    while (true) {
      try {
        return await call();
      } catch (e) {
        attempt++;
        if (attempt >= 3 || !_isTransient(e)) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
      }
    }
  }

  String _sheetOf(String rangeOrName) {
    final bang = rangeOrName.indexOf('!');
    final name = bang == -1 ? rangeOrName : rangeOrName.substring(0, bang);
    return name.replaceAll("'", '');
  }

  void _invalidate(String sheetName) {
    _generation[sheetName] = (_generation[sheetName] ?? 0) + 1;
    _cache.remove(sheetName);
    _inflight.remove(sheetName);
  }

  // ───────────────────────── on-device mirror ─────────────────────────

  static String _persistKey(String sheetName) => 'sheetCache_v1_$sheetName';

  void _persist(String sheetName, List<List<dynamic>> values) {
    try {
      final encoded = jsonEncode(values);
      if (_lastPersisted[sheetName] == encoded) return;
      _lastPersisted[sheetName] = encoded;
      unawaited(
        SharedPreferencesService().setString(_persistKey(sheetName), encoded),
      );
    } catch (_) {
      // Mirroring is a best-effort speed-up; never let it break a read.
    }
  }

  /// Last good copy of a catalogue sheet saved on this device, or null.
  /// Used ONLY to paint the first frame quickly — always follow it with a
  /// real read.
  List<List<dynamic>>? cachedSheet(String sheetName) {
    if (!_persistedSheets.contains(sheetName)) return null;
    try {
      final raw = SharedPreferencesService().getString(_persistKey(sheetName));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as List;
      return decoded
          .map<List<dynamic>>((row) => List<dynamic>.from(row as List))
          .toList();
    } catch (_) {
      return null;
    }
  }

  /// Same as [cachedSheet] but shaped like [getSheetDataWithHeaders].
  Map<String, List<dynamic>>? cachedSheetData(String sheetName) {
    final rows = cachedSheet(sheetName);
    if (rows == null || rows.isEmpty) return null;
    return rowsToColumnMap(rows);
  }

  // ───────────────────────── reads ─────────────────────────

  /// Get the first row of a sheet (its headers) without downloading the data.
  Future<List<String>> getHeaders(String sheetName) async {
    try {
      await init();
      final response = await _limited(
        () => _withRetry(
          () => _sheetsApi.spreadsheets.values.get(
            AppConfig.spreadsheetId,
            '$sheetName!1:1',
          ),
        ),
      );
      final values = response.values ?? [];
      if (values.isEmpty) return [];
      return values.first.map((e) => e.toString()).toList();
    } catch (e) {
      debugPrint('Error reading headers of $sheetName: $e');
      return [];
    }
  }

  // Ensure sheet exists and insert headers into the first row
  Future<void> insertHeaders(String sheetName, List<String> headers) async {
    await createSheetIfNotExists(sheetName);

    await writeToSheet(
      sheetName: sheetName,
      values: [headers],
      range: '$sheetName!A1',
    );
  }

  /// Read data from a sheet. Returns an empty list on failure (as before).
  ///
  /// [fresh] bypasses the 5-second cache — use it before a read-modify-write
  /// (e.g. locating a row) so a stale copy can never be acted on.
  Future<List<List<dynamic>>> readSheet(
    String sheetName, {
    bool fresh = false,
  }) async {
    if (!fresh) {
      final hit = _cache[sheetName];
      if (hit != null && DateTime.now().difference(hit.at) < _cacheTtl) {
        return List<List<dynamic>>.from(hit.values);
      }
      final pending = _inflight[sheetName];
      if (pending != null) {
        return List<List<dynamic>>.from(await pending);
      }
    }

    final future = _fetchSheet(sheetName);
    _inflight[sheetName] = future;
    try {
      return List<List<dynamic>>.from(await future);
    } finally {
      if (identical(_inflight[sheetName], future)) {
        _inflight.remove(sheetName);
      }
    }
  }

  Future<List<List<dynamic>>> _fetchSheet(String sheetName) async {
    final generation = _generation[sheetName] ?? 0;
    try {
      await init();
      final response = await _limited(
        () => _withRetry(
          () => _sheetsApi.spreadsheets.values.get(
            AppConfig.spreadsheetId,
            sheetName,
          ),
        ),
      );
      final values = response.values ?? <List<dynamic>>[];

      // Only keep the result if nothing wrote to this sheet meanwhile.
      if ((_generation[sheetName] ?? 0) == generation) {
        _cache[sheetName] = _CacheEntry(values, DateTime.now());
        if (_persistedSheets.contains(sheetName)) _persist(sheetName, values);
      }
      return values;
    } catch (e) {
      debugPrint('Error reading sheet $sheetName: $e');
      return <List<dynamic>>[];
    }
  }

  // ───────────────────────── writes ─────────────────────────

  // Write data to a sheet
  Future<void> writeToSheet({
    required String sheetName,
    required List<List<dynamic>> values,
    String? range,
  }) async {
    await init();

    try {
      final valueRange = ValueRange()
        ..values = values
        ..majorDimension = 'ROWS';

      final updateRange = range ?? '$sheetName!A1';

      await _limited(
        () => _sheetsApi.spreadsheets.values.update(
          valueRange,
          AppConfig.spreadsheetId,
          updateRange,
          valueInputOption: 'USER_ENTERED',
        ),
      );
      _invalidate(sheetName);
      _invalidate(_sheetOf(updateRange));
    } catch (e) {
      debugPrint('Error writing to sheet $sheetName: $e');
      throw AppException(ErrorHelper.friendly(e));
    }
  }

  /// True only when cell A1 is empty (cheap check — does not download the sheet).
  Future<bool> _isSheetEmpty(String sheetName) async {
    try {
      final response = await _limited(
        () => _sheetsApi.spreadsheets.values.get(
          AppConfig.spreadsheetId,
          '$sheetName!A1:A1',
        ),
      );
      return (response.values ?? []).isEmpty;
    } catch (_) {
      return false; // when unsure, never overwrite row 1
    }
  }

  // Appends data to a sheet. If the sheet is empty, automatically writes [defaultHeaders] first.
  Future<void> appendToSheet({
    required String sheetName,
    required List<dynamic> rowData,
    List<String>? defaultHeaders,
  }) async {
    await init();

    try {
      if (defaultHeaders != null &&
          defaultHeaders.isNotEmpty &&
          await _isSheetEmpty(sheetName)) {
        await writeToSheet(
          sheetName: sheetName,
          values: [defaultHeaders],
          range: '$sheetName!A1',
        );
      }

      final valueRange = ValueRange()
        ..values = [rowData]
        ..majorDimension = 'ROWS';

      await _limited(
        () => _sheetsApi.spreadsheets.values.append(
          valueRange,
          AppConfig.spreadsheetId,
          '$sheetName!A1',
          valueInputOption: 'USER_ENTERED',
          insertDataOption: 'INSERT_ROWS',
        ),
      );
      _invalidate(sheetName);
    } catch (e) {
      debugPrint('Error appending to sheet $sheetName: $e');
      throw AppException(ErrorHelper.friendly(e));
    }
  }

  // Update specific cell
  Future<void> updateCell({
    required String sheetName,
    required String cellReference,
    required dynamic value,
  }) async {
    await init();

    try {
      final valueRange = ValueRange()
        ..values = [
          [value]
        ]
        ..majorDimension = 'ROWS';

      await _limited(
        () => _sheetsApi.spreadsheets.values.update(
          valueRange,
          AppConfig.spreadsheetId,
          '$sheetName!$cellReference',
          valueInputOption: 'USER_ENTERED',
        ),
      );
      _invalidate(sheetName);
    } catch (e) {
      debugPrint('Error updating cell: $e');
      throw AppException(ErrorHelper.friendly(e));
    }
  }

  /// Locates the 1-based sheet row number (row 1 = headers) of the row
  /// whose [idColumn] cell equals [id]. Returns null if the sheet, the
  /// column, or the id isn't found.
  ///
  /// This is what makes single-row updates possible — without it, every
  /// status/message/stock change had to rewrite the entire sheet, which
  /// is slow and risks clobbering concurrent writes. Always reads FRESH
  /// data so a row index is never computed from a stale copy.
  Future<int?> findRowIndexById({
    required String sheetName,
    required String idColumn,
    required String id,
  }) async {
    final rows = await readSheet(sheetName, fresh: true);
    if (rows.isEmpty) return null;

    final headers = rows.first.map((e) => e.toString()).toList();
    final colIndex = headers.indexOf(idColumn);
    if (colIndex == -1) return null;

    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (colIndex < row.length && row[colIndex]?.toString() == id) {
        return i + 1; // Sheets rows are 1-indexed and row 1 is the header.
      }
    }
    return null;
  }

  /// Overwrites a single existing row in place, e.g. row 5 becomes
  /// `$sheetName!A5`. Use with [findRowIndexById] instead of
  /// [writeToSheet]-ing the whole sheet for a one-row change.
  Future<void> updateRow({
    required String sheetName,
    required int rowIndex,
    required List<dynamic> rowData,
  }) async {
    await writeToSheet(
      sheetName: sheetName,
      values: [rowData],
      range: '$sheetName!A$rowIndex',
    );
  }

  // ───────────────────────── sheet management ─────────────────────────

  // Create a new sheet if it doesn't exist
  Future<void> createSheetIfNotExists(String sheetName) async {
    await init();
    if (_knownSheets?.contains(sheetName) ?? false) return;

    try {
      final spreadsheet = await _limited(
        () => _sheetsApi.spreadsheets.get(AppConfig.spreadsheetId),
      );
      final titles = (spreadsheet.sheets ?? [])
          .map((sheet) => sheet.properties?.title)
          .whereType<String>()
          .toSet();
      _knownSheets = titles;

      if (!titles.contains(sheetName)) {
        final sheetProperties = SheetProperties()..title = sheetName;

        final addSheetRequest = AddSheetRequest()
          ..properties = sheetProperties;

        final batchUpdateRequest = BatchUpdateSpreadsheetRequest()
          ..requests = [Request()..addSheet = addSheetRequest];

        await _limited(
          () => _sheetsApi.spreadsheets.batchUpdate(
            batchUpdateRequest,
            AppConfig.spreadsheetId,
          ),
        );
        _knownSheets?.add(sheetName);
        _invalidate(sheetName);
        debugPrint('Sheet $sheetName created successfully');
      }
    } catch (e) {
      debugPrint('Error creating sheet $sheetName: $e');
    }
  }

  // Delete a sheet
  Future<void> deleteSheet(String sheetName) async {
    await init();

    try {
      final spreadsheet = await _limited(
        () => _sheetsApi.spreadsheets.get(AppConfig.spreadsheetId),
      );
      final sheet = spreadsheet.sheets?.firstWhere(
        (sheet) => sheet.properties?.title == sheetName,
      );

      final sheetId = sheet?.properties?.sheetId;

      if (sheetId != null) {
        final deleteSheetRequest = DeleteSheetRequest()..sheetId = sheetId;
        final batchUpdateRequest = BatchUpdateSpreadsheetRequest()
          ..requests = [Request()..deleteSheet = deleteSheetRequest];

        await _limited(
          () => _sheetsApi.spreadsheets.batchUpdate(
            batchUpdateRequest,
            AppConfig.spreadsheetId,
          ),
        );
        _knownSheets?.remove(sheetName);
        _invalidate(sheetName);
        debugPrint('Sheet $sheetName deleted successfully');
      }
    } catch (e) {
      debugPrint('Error deleting sheet $sheetName: $e');
    }
  }

  // Clear a sheet
  Future<void> clearSheet(String sheetName) async {
    await init();

    try {
      await _limited(
        () => _sheetsApi.spreadsheets.values.clear(
          ClearValuesRequest(),
          AppConfig.spreadsheetId,
          sheetName,
        ),
      );
      _invalidate(sheetName);
    } catch (e) {
      debugPrint('Error clearing sheet $sheetName: $e');
    }
  }

  final Set<String> _columnsEnsured = {};

  /// Makes sure [columns] exist in the header row of [sheetName], appending
  /// any missing ones to the right of the existing headers. Existing data
  /// is never touched, so adding a new field (e.g. `soldBy`) is safe for a
  /// sheet that is already full of live rows. Runs once per app session.
  Future<void> ensureColumns(String sheetName, List<String> columns) async {
    final key = '$sheetName|${columns.join(",")}';
    if (_columnsEnsured.contains(key)) return;

    final headers = await getHeaders(sheetName);
    if (headers.isEmpty) return; // brand-new sheet: the caller writes all headers

    final missing = columns.where((c) => !headers.contains(c)).toList();
    if (missing.isNotEmpty) {
      await writeToSheet(
        sheetName: sheetName,
        values: [missing],
        range: '$sheetName!${_columnLetter(headers.length)}1',
      );
    }
    _columnsEnsured.add(key);
  }

  /// 0 → A, 25 → Z, 26 → AA …
  static String _columnLetter(int zeroBasedIndex) {
    var n = zeroBasedIndex;
    var letters = '';
    while (true) {
      letters = String.fromCharCode(65 + (n % 26)) + letters;
      n = (n ~/ 26) - 1;
      if (n < 0) break;
    }
    return letters;
  }

  // ───────────────────────── helpers ─────────────────────────

  // Get all data from a sheet with headers
  Future<Map<String, List<dynamic>>> getSheetDataWithHeaders(
      String sheetName) async {
    final values = await readSheet(sheetName);
    if (values.isEmpty) return {};
    return rowsToColumnMap(values);
  }

  /// Turns raw sheet rows (row 0 = headers) into {header: [column values]}.
  static Map<String, List<dynamic>> rowsToColumnMap(
      List<List<dynamic>> values) {
    if (values.isEmpty) return {};

    final headers = values.first.map((e) => e.toString()).toList();
    final data = <String, List<dynamic>>{};

    for (var i = 0; i < headers.length; i++) {
      data[headers[i]] = [];
      for (var j = 1; j < values.length; j++) {
        if (values[j].length > i) {
          data[headers[i]]!.add(values[j][i]);
        } else {
          data[headers[i]]!.add(null);
        }
      }
    }

    return data;
  }
}

class _CacheEntry {
  final List<List<dynamic>> values;
  final DateTime at;
  _CacheEntry(this.values, this.at);
}
