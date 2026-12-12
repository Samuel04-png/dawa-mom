import 'package:flutter/material.dart';

/// Baby-mode dates in words, never a numeric day/month: "4 December" this
/// year, "5 June 2027" otherwise. The month name comes from the app's
/// localizations, so it follows the mother's language.
extension BabyDates on MaterialLocalizations {
  String babyDate(DateTime date, {DateTime? today}) {
    final now = today ?? DateTime.now();
    final monthYear = formatMonthYear(date).trim();
    final space = monthYear.lastIndexOf(' ');
    final month = space > 0 ? monthYear.substring(0, space) : monthYear;
    final text = '${date.day} $month';
    return date.year == now.year ? text : '$text ${date.year}';
  }
}
