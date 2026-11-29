import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/book.dart';
import '../models/reading_status.dart';

/// Сервис для поиска книг в Open Library.
/// Внедрение http.Client позволяет подменять его на MockClient в тестах.
class OpenLibraryService {
  final http.Client _client;

  /// [client] опционален: если не передан, создаётся реальный клиент.
  OpenLibraryService([http.Client? client]) : _client = client ?? http.Client();

  /// Поиск книг по запросу.
  /// Возвращает список найденных книг или пустой список при отсутствии результатов.
  Future<List<Book>> search(String query, {int limit = 20}) async {
    if (query.trim().isEmpty) return [];

    final uri = Uri.https('openlibrary.org', '/search.json', {
      'q': query,
      'limit': '$limit',
      'fields':
          'title,author_name,first_publish_year,number_of_pages_median,subject,cover_i',
    });

    try {
      // Таймаут 10 секунд, как требует методичка
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw http.ClientException(
          'Open Library вернул статус ${response.statusCode}',
          uri,
        );
      }

      // ВАЖНО: декодируем bodyBytes, а не body, чтобы сохранить кириллицу
      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final docs = (json['docs'] as List?) ?? const [];

      return docs
          .cast<Map<String, dynamic>>()
          .map(_mapToBook)
          .where((book) => book.title.isNotEmpty)
          .toList();
    } on http.ClientException {
      rethrow; // Пробрасываем сетевые ошибки дальше для обработки в main
    } on FormatException catch (e) {
      throw FormatException('Некорректный ответ сервера: ${e.message}');
    }
  }

  /// Освобождение ресурсов. Обязательно вызывать после завершения работы.
  void dispose() {
    _client.close();
  }

  /// Маппинг ответа API на модель Book.
  /// Обрабатывает отсутствие полей, пустые массивы и null-значения.
  static Book _mapToBook(Map<String, dynamic> doc) {
    final String title = doc['title'] as String? ?? 'Без названия';

    // author_name - массив строк, берём первый элемент
    final List<dynamic>? authors = doc['author_name'] as List?;
    final String author = (authors?.isNotEmpty == true && authors![0] is String)
        ? authors[0] as String
        : 'Автор неизвестен';

    // first_publish_year может отсутствовать или быть списком
    int year = 0;
    final dynamic yearField = doc['first_publish_year'];
    if (yearField is int) {
      year = yearField;
    } else if (yearField is List &&
        yearField.isNotEmpty &&
        yearField[0] is int) {
      year = yearField[0] as int;
    }

    // number_of_pages_median может отсутствовать
    int pages = 0;
    final dynamic pagesField = doc['number_of_pages_median'];
    if (pagesField is int) {
      pages = pagesField;
    } else if (pagesField is List &&
        pagesField.isNotEmpty &&
        pagesField[0] is int) {
      pages = pagesField[0] as int;
    }

    // subject - массив жанров, берём первые 3
    final List<dynamic>? subjects = doc['subject'] as List?;
    final Set<String> genres = <String>{};
    if (subjects != null) {
      for (int i = 0; i < subjects.length && i < 3; i++) {
        if (subjects[i] is String) {
          genres.add(subjects[i] as String);
        }
      }
    }

    // cover_i - ID обложки (пока не используем в модели Book, но оставляем для будущего)
    // Если захочешь добавить поле coverUrl в класс Book - раскомментируй передачу в конструктор
    /*
    String? coverUrl;
    final dynamic coverId = doc['cover_i'];
    if (coverId != null) {
      coverUrl = 'https://covers.openlibrary.org/b/id/$coverId-M.jpg';
    }
    */

    return Book(
      title: title,
      author: author,
      year: year,
      pages: pages,
      genres: genres,
      status: ReadingStatus.planned,
    );
  }
}
