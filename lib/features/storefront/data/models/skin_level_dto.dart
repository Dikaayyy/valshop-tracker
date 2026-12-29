class SkinLevelDto {
  const SkinLevelDto({
    required this.uuid,
    required this.displayName,
    this.displayIcon,
  });

  final String uuid;
  final String displayName;
  final String? displayIcon;

  factory SkinLevelDto.fromJson(Map<String, dynamic> json) {
    final uuid = json['uuid'];
    final displayName = json['displayName'];
    final rawIcon = json['displayIcon'];

    if (uuid is! String || uuid.trim().isEmpty) {
      throw const FormatException('Missing skin level uuid');
    }
    if (displayName is! String || displayName.trim().isEmpty) {
      throw const FormatException('Missing skin level displayName');
    }

    String? icon;
    if (rawIcon is String && rawIcon.trim().isNotEmpty) {
      icon = rawIcon.trim();
    }

    return SkinLevelDto(
      uuid: uuid.trim(),
      displayName: displayName.trim(),
      displayIcon: icon,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'uuid': uuid,
        'displayName': displayName,
        'displayIcon': displayIcon,
      };
}
