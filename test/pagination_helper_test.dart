import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/data/pagination_helper.dart';

void main() {
  test('PaginationHelper loads pages of 30 and stops when fewer returned', () async {
    final helper = PaginationHelper<int>(
      pageSize: 30,
      fetcher: (page, perPage) async {
        if (page == 1) return List.generate(30, (i) => i);
        return [30, 31];
      },
    );

    await helper.loadInitial();
    expect(helper.items.length, 30);
    expect(helper.hasMore, isTrue);

    await helper.loadMore();
    expect(helper.items.length, 32);
    expect(helper.hasMore, isFalse);
  });

  test('PaginationHelper sets friendly rate-limit error on 403', () async {
    final helper = PaginationHelper<int>(
      fetcher: (_, __) async => throw Exception('403 rate limit exceeded'),
    );

    await helper.loadInitial();
    expect(helper.error, contains('rate limit'));
  });
}
