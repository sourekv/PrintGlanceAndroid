import 'package:flutter_test/flutter_test.dart';
import 'package:print_glance_android/mqtt_service.dart';

void main() {
  group('decodeHtmlEntities', () {
    test('text without an ampersand is returned unchanged', () {
      expect(decodeHtmlEntities('Benchy v2'), 'Benchy v2');
      expect(decodeHtmlEntities(''), '');
    });

    test('&amp; becomes an ampersand', () {
      expect(decodeHtmlEntities('Tom &amp; Jerry'), 'Tom & Jerry');
    });

    test('the other named entities are decoded', () {
      expect(decodeHtmlEntities('&lt;a&gt; &quot;x&quot; &apos;y&apos;'),
          '<a> "x" \'y\'');
    });

    test('numeric references are decoded', () {
      expect(decodeHtmlEntities('it&#39;s'), "it's");
      expect(decodeHtmlEntities('it&#x27;s'), "it's");
      expect(decodeHtmlEntities('&#X41;'), 'A');
    });

    test('the text is decoded in one pass only', () {
      expect(decodeHtmlEntities('&amp;lt;'), '&lt;');
      expect(decodeHtmlEntities('&amp;amp;'), '&amp;');
    });

    test('unknown entities and invalid references are left as they are', () {
      expect(decodeHtmlEntities('&nbsp; &foo;'), '&nbsp; &foo;');
      expect(decodeHtmlEntities('&#0; &#xD800; &#1114112;'),
          '&#0; &#xD800; &#1114112;');
    });

    test('a lone ampersand or an unfinished entity is left as it is', () {
      expect(decodeHtmlEntities('A & B'), 'A & B');
      expect(decodeHtmlEntities('A &amp B'), 'A &amp B');
      expect(decodeHtmlEntities('&'), '&');
    });
  });
}
