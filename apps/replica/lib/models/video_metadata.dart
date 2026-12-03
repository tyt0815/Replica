String formatVideoMetadata(
  String text, {
  required DateTime now,
  String viewsPrefix = '조회수 ',
  bool allowBareViews = false,
}) {
  final value = text.trim();
  final views = RegExp(
    r'^(?:조회수\s*)?([\d.,\s]+)\s*([kmb천만억]?)\s*(?:views?|회)?$',
    caseSensitive: false,
  ).firstMatch(value);
  if (views != null &&
      (allowBareViews ||
          value.toLowerCase().contains('view') ||
          value.startsWith('조회수') ||
          value.endsWith('회'))) {
    final number = double.tryParse(views[1]!.replaceAll(RegExp(r'[,\s]'), ''));
    final multiplier = switch (views[2]!.toLowerCase()) {
      'k' => 1000,
      '천' => 1000,
      'm' => 1000000,
      'b' => 1000000000,
      '만' => 10000,
      '억' => 100000000,
      _ => 1,
    };
    if (number != null && number.isFinite) {
      return '$viewsPrefix${formatVideoViews((number * multiplier).round())}';
    }
  }

  final koRelative = RegExp(
    r'^(?:(?:스트리밍\s*시간|최초\s*공개|게시일)\s*:?\s*)?(\d+)\s*(초|분|시간|일|주|개월|년)\s*전$',
  ).firstMatch(value);
  if (koRelative != null) {
    return '${koRelative[1]}${koRelative[2]} 전';
  }

  final relative = RegExp(
    r'^(?:(?:streamed|premiered)\s+)?(\d+)\s+(seconds?|minutes?|hours?|days?|weeks?|months?|years?)\s+ago$',
    caseSensitive: false,
  ).firstMatch(value);
  if (relative != null) {
    final unit = relative[2]!.toLowerCase().replaceFirst(RegExp(r's$'), '');
    final translated = const {
      'second': '초',
      'minute': '분',
      'hour': '시간',
      'day': '일',
      'week': '주',
      'month': '개월',
      'year': '년',
    };
    return '${relative[1]}${translated[unit]} 전';
  }

  final date = _parsePublication(value);
  if (date == null || date.time.isAfter(now)) return value;
  if (date.dateOnly) {
    final days = DateTime.utc(now.year, now.month, now.day)
        .difference(
          DateTime.utc(date.time.year, date.time.month, date.time.day),
        )
        .inDays;
    return days == 0 ? '오늘' : formatVideoAge(Duration(days: days));
  }
  return formatVideoAge(now.difference(date.time));
}

String formatVideoViews(int views) {
  if (views < 10000) return '$views';
  final large = views >= 100000000;
  final tenths = views ~/ (large ? 10000000 : 1000);
  final unit = large ? '억' : '만';
  final decimal = tenths % 10;
  return decimal == 0
      ? '${tenths ~/ 10}$unit'
      : '${tenths ~/ 10}.$decimal$unit';
}

String formatVideoAge(Duration age) {
  if (age.inDays >= 365) return '${age.inDays ~/ 365}년 전';
  if (age.inDays >= 30) return '${age.inDays ~/ 30}개월 전';
  if (age.inDays > 0) return '${age.inDays}일 전';
  if (age.inHours > 0) return '${age.inHours}시간 전';
  if (age.inMinutes > 0) return '${age.inMinutes}분 전';
  return '${age.inSeconds.clamp(0, 59)}초 전';
}

DateTime? parseVideoPublicationDate(String text) =>
    _parsePublication(text.trim())?.time;

({DateTime time, bool dateOnly})? _parsePublication(String rawText) {
  final text = rawText
      .trim()
      .replaceFirst(
        RegExp(
          r'^(?:스트리밍\s*시간|최초\s*공개|게시일|streamed\s+live\s+on|premiered|published\s+on)\s*:?\s*',
          caseSensitive: false,
        ),
        '',
      )
      .trim();
  final numeric = RegExp(
    r'^(\d{4})\s*[-./년]\s*(\d{1,2})\s*[-./월]\s*(\d{1,2})\s*[.일]?$',
  ).firstMatch(text);
  if (numeric != null) {
    return _dateOnly(
      int.parse(numeric[1]!),
      int.parse(numeric[2]!),
      int.parse(numeric[3]!),
    );
  }
  final koreanMonthDayYear = RegExp(
    r'^(\d{1,2})\s*월\s*(\d{1,2})\s*일,?\s+(\d{4})\s*년?$',
  ).firstMatch(text);
  if (koreanMonthDayYear != null) {
    return _dateOnly(
      int.parse(koreanMonthDayYear[3]!),
      int.parse(koreanMonthDayYear[1]!),
      int.parse(koreanMonthDayYear[2]!),
    );
  }
  if (RegExp(r'^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}').hasMatch(text)) {
    final time = DateTime.tryParse(text);
    return time == null ? null : (time: time, dateOnly: false);
  }

  final yearFirst = RegExp(r'^(\d{4})\s+([a-zA-Z]+)\.?\s+(\d{1,2})$')
      .firstMatch(text);
  final monthFirst = RegExp(r'^([a-zA-Z]+)\.?\s+(\d{1,2}),?\s+(\d{4})$')
      .firstMatch(text);
  final dayFirst = RegExp(r'^(\d{1,2})\s+([a-zA-Z]+)\.?\s+(\d{4})$')
      .firstMatch(text);
  final (year, month, day) = switch ((yearFirst, monthFirst, dayFirst)) {
    (final match?, _, _) => (match[1]!, match[2]!, match[3]!),
    (_, final match?, _) => (match[3]!, match[1]!, match[2]!),
    (_, _, final match?) => (match[3]!, match[2]!, match[1]!),
    _ => ('', '', ''),
  };
  if (month.length < 3) return null;
  const months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];
  final index = months.indexOf(month.substring(0, 3).toLowerCase());
  return index < 0
      ? null
      : _dateOnly(int.parse(year), index + 1, int.parse(day));
}

({DateTime time, bool dateOnly})? _dateOnly(int year, int month, int day) {
  final time = DateTime(year, month, day);
  return time.month == month && time.day == day
      ? (time: time, dateOnly: true)
      : null;
}
