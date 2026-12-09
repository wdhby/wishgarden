import 'package:flutter_test/flutter_test.dart';
import 'package:wishgarden/config.dart';
import 'package:wishgarden/services/crisis.dart';
import 'package:wishgarden/services/place.dart';
import 'package:wishgarden/services/tz_country.dart';

void main() {
  test('危机词识别：中英文都能识别，普通愿望不误报', () {
    expect(Crisis.detect('最近真的不想活了'), isTrue);
    expect(Crisis.detect('I want to die'), isTrue);
    expect(Crisis.detect('I   want  to die'), isTrue);
    expect(Crisis.detect('希望妈妈的手术顺利'), isFalse);
    expect(Crisis.detect('pass my driving test'), isFalse);
  });

  test('昼夜：06:00–18:59 为白天', () {
    expect(isNightNow(DateTime(2026, 1, 1, 5, 59)), isTrue);
    expect(isNightNow(DateTime(2026, 1, 1, 6, 0)), isFalse);
    expect(isNightNow(DateTime(2026, 1, 1, 18, 59)), isFalse);
    expect(isNightNow(DateTime(2026, 1, 1, 19, 0)), isTrue);
  });

  test('地块图片路径', () {
    expect(plotImage(3, false), 'assets/images/plot_day_3.jpg');
    expect(plotImage(9, true), 'assets/images/plot_night_5.jpg');
  });

  test('时区推国家：伦敦是英国，上海是中国', () {
    expect(tzCountry['Europe/London'], 'GB');
    expect(tzCountry['Asia/Shanghai'], 'CN');
    expect(tzCountry['America/New_York'], 'US');
  });

  test('热线按时区国家选，不看语言设置', () {
    Place.lastCountry = 'GB';
    expect(Crisis.helplines().first.dial, '116123');
    Place.lastCountry = 'CN';
    expect(Crisis.helplines().first.dial, '12356');
  });

  test('国旗表情', () {
    expect(flagEmoji('GB'), '🇬🇧');
    expect(flagEmoji('cn'), '🇨🇳');
    expect(flagEmoji(''), '🌍');
  });
}
