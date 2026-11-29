import 'dart:convert';
import 'package:test/test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:bookshelf_console/services/open_library_service.dart';

void main() {
  group('OpenLibraryService', () {
    test('Корректно маппит полный ответ API', () async {
      // Имитируем успешный ответ с кириллицей
      final mockResponse = jsonEncode({
        'docs': [
          {
            'title': 'Война и мир',
            'author_name': ['Л. Н. Толстой'],
            'first_publish_year': 1869,
            'number_of_pages_median': 1225,
            'subject': ['роман', 'классика', 'история', 'философия'],
            'cover_i': 8228371,
          },
        ],
      });

      // ВАЖНО: указываем encoding: utf8, чтобы MockClient не упал на кириллице
      final client = MockClient((request) async {
        return http.Response(
          mockResponse,
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = OpenLibraryService(client);
      final books = await service.search('tolstoy');

      expect(books.length, 1);
      expect(books[0].title, 'Война и мир');
      expect(books[0].author, 'Л. Н. Толстой');
      expect(books[0].year, 1869);
      expect(books[0].pages, 1225);
      expect(books[0].genres.length, 3); // Берём только 3 жанра
      expect(books[0].status.name, 'planned');

      service.dispose();
    });

    test('Обрабатывает отсутствие полей и пустые массивы', () async {
      final mockResponse = jsonEncode({
        'docs': [
          {
            'title': 'Книга без автора и года',
            // author_name отсутствует
            // first_publish_year отсутствует
            'number_of_pages_median': [], // Пустой массив
            'subject': null,
          },
        ],
      });

      final client = MockClient((request) async {
        return http.Response(
          mockResponse,
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = OpenLibraryService(client);
      final books = await service.search('test');

      expect(books.length, 1);
      expect(books[0].title, 'Книга без автора и года');
      expect(books[0].author, 'Автор неизвестен'); // Значение по умолчанию
      expect(books[0].year, 0); // Значение по умолчанию
      expect(books[0].pages, 0);
      expect(books[0].genres.isEmpty, true);

      service.dispose();
    });

    test('Пустой запрос возвращает пустой список', () async {
      final service = OpenLibraryService();
      final books = await service.search('   ');
      expect(books.isEmpty, true);
      service.dispose();
    });
  });
}
