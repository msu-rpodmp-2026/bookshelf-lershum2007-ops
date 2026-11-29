import 'dart:async';
import 'dart:convert';
import 'dart:io';

// Вспомогательная функция вывода в UTF-8 (как в основном проекте)
void out(Object? s) => stdout.add(utf8.encode('$s\n'));

/// Задание 1. Порядок выполнения асинхронного кода.
/// Демонстрирует работу очередей событий и микрозадач.
void demoTaskOrder() {
  out('=== Задание 1. Порядок выполнения ===');
  print('A'); // Синхронный код
  Future(() => print('B')); // Очередь событий (Event Queue)
  Future.delayed(Duration.zero, () => print('C')); // Очередь событий
  Future.value(
    0,
  ).then((_) => print('D')); // Очередь микрозадач (Microtask Queue)
  scheduleMicrotask(
    () => print('E'),
  ); // Очередь микрозадач (приоритет выше Event Queue)
  print('F'); // Синхронный код
  out('');
}

/// Задание 2. Future и async/await.
/// Имитация длительных операций и их параллельное выполнение.
Future<void> demoFutures() async {
  out('=== Задание 2. Future и async/await ===');

  // Функция имитации длительной задачи
  Future<String> slowTask(String name, int seconds) async {
    await Future.delayed(Duration(seconds: seconds));
    return '$name выполнена за $seconds сек.';
  }

  // 1. Последовательное выполнение
  final sw1 = Stopwatch()..start();
  final r1 = await slowTask('Задача 1', 2);
  final r2 = await slowTask('Задача 2', 2);
  final r3 = await slowTask('Задача 3', 2);
  sw1.stop();
  out('Последовательно: ${sw1.elapsedMilliseconds} мс');
  out('  $r1, $r2, $r3');

  // 2. Параллельное выполнение через Future.wait
  final sw2 = Stopwatch()..start();
  final results = await Future.wait([
    slowTask('Задача A', 2),
    slowTask('Задача B', 2),
    slowTask('Задача C', 2),
  ]);
  sw2.stop();
  out('Параллельно (wait): ${sw2.elapsedMilliseconds} мс');
  out('  Результаты: $results');

  // 3. Future.any (первый завершившийся)
  final first = await Future.any([
    slowTask('Медленная', 3),
    slowTask('Быстрая', 1),
  ]);
  out('Первая завершилась: $first');

  // 4. Timeout с перехватом исключения
  try {
    await slowTask('Очень медленная', 5).timeout(const Duration(seconds: 2));
  } on TimeoutException catch (e) {
    out('Timeout пойман: ${e.message}');
  }

  // 5. Забытый await (демонстрация проблемы)
  out('\nДемонстрация забытого await:');
  unawaited(
    slowTask('Забытая задача', 1).then((res) {
      out(
        '  Эта задача выполнилась ПОСЛЕ того, как функция уже вернула управление!',
      );
    }),
  );
  out('Функция demoFutures завершилась, но "Забытая задача" ещё работает...');
  await Future.delayed(
    const Duration(milliseconds: 100),
  ); // Небольшая пауза для завершения
  out('');
}

/// Задание 3. Потоки Stream.
/// Генератор книг, потребление потока и broadcast-контроллер.
Future<void> demoStreams() async {
  out('=== Задание 3. Потоки Stream ===');

  // 1. Генератор Stream<Book> с задержкой
  Stream<String> generateBooks() async* {
    final books = ['Война и мир', '1984', 'Дюна', 'Основы Dart'];
    for (final book in books) {
      await Future.delayed(const Duration(milliseconds: 300));
      yield book;
    }
  }

  // 2. Потребление через await for
  out('Поток через await for:');
  await for (final book in generateBooks()) {
    out('  Получена книга: $book');
  }

  // 3. Цепочка операторов where -> map -> take
  out('\nЦепочка операторов (where/map/take):');
  final filtered = generateBooks()
      .where((b) => b.length > 5)
      .map((b) => b.toUpperCase())
      .take(2);
  await for (final book in filtered) {
    out('  Отфильтровано: $book');
  }

  // 4. Broadcast StreamController
  out('\nBroadcast StreamController:');
  final controller = StreamController<String>.broadcast();

  // Подписка 1
  final sub1 = controller.stream.listen((event) {
    out('  Подписка 1 получила: $event');
  });

  // Подписка 2
  final sub2 = controller.stream.listen((event) {
    out('  Подписка 2 получила: $event');
  });

  controller.add('Книга добавлена');
  controller.add('Книга удалена');

  // Обязательно закрываем контроллер и отменяем подписки!
  await controller.close();
  await sub1.cancel();
  await sub2.cancel();
  out('Контроллер закрыт, подписки отменены.');
  out('');
}

Future<void> main() async {
  demoTaskOrder();
  await demoFutures();
  await demoStreams();
  out('Все демонстрации завершены.');
}
