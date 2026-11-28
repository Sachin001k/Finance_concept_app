/// The three kinds of weather at the stall.
enum Weather {
  sunny('Sunny'),
  normal('Cloudy'),
  rainy('Rainy');

  const Weather(this.label);

  /// Word shown to the player (with an icon, never colour alone).
  final String label;
}

/// What tomorrow will be like at the stall.
///
/// The player sees [forecast] and [examDay] BEFORE choosing a price and
/// quantity. The real [weather] is only revealed after the day is played,
/// because forecasts can be wrong — just like real business decisions,
/// you plan with imperfect information.
class DayConditions {
  const DayConditions({required this.weather, required this.examDay, required this.forecast});

  /// The weather that will really happen (hidden from the player until the day ends).
  final Weather weather;

  /// Exams at school: students are busy, so fewer customers. This is on the
  /// school timetable, so the player knows it in advance.
  final bool examDay;

  /// What the weather forecast says. Usually right, but not always.
  final Weather forecast;

  /// True when the forecast matched the real weather.
  bool get forecastWasRight => forecast == weather;

  DayConditions copyWith({Weather? weather, bool? examDay, Weather? forecast}) => DayConditions(
    weather: weather ?? this.weather,
    examDay: examDay ?? this.examDay,
    forecast: forecast ?? this.forecast,
  );

  Map<String, dynamic> toJson() => {'weather': weather.name, 'examDay': examDay, 'forecast': forecast.name};
}
