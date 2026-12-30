/// Type of marine/fishing waypoint marker shown on the map.
enum MarkType {
  fishFew,
  fishMany,
  rocks,
  sand,
  wreck,
  anchor,
  danger,
  warning,
  flagRed,
  flagGreen,
  checkGreen,
  buoy,
  buoyGreen,
  lifebuoy,
}

extension MarkTypeLabel on MarkType {
  String get label => switch (this) {
        MarkType.fishFew => 'سمكة قليلة',
        MarkType.fishMany => 'أسماك',
        MarkType.rocks => 'صخور',
        MarkType.sand => 'رمل',
        MarkType.wreck => 'حطام',
        MarkType.anchor => 'مرساة',
        MarkType.danger => 'خطر',
        MarkType.warning => 'تنبيه',
        MarkType.flagRed => 'علامة حمراء',
        MarkType.flagGreen => 'علامة خضراء',
        MarkType.checkGreen => 'صح خضراء',
        MarkType.buoy => 'بويا حمراء',
        MarkType.buoyGreen => 'بويا خضراء',
        MarkType.lifebuoy => 'عوامة نجاة',
      };
}

/// Unknown saved values are treated as an untyped waypoint so older or
/// newer saved data cannot prevent the rest of the waypoint list from loading.
MarkType? markTypeFromJson(Object? value) {
  if (value is! String) return null;
  for (final type in MarkType.values) {
    if (type.name == value) return type;
  }
  return null;
}
