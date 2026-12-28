const Map<String, String> _hallImageAssets = {
  'anfal marriage hall': 'assets/images/halls/anfal_hall.webp',
  'eden marquee': 'assets/images/halls/eden_marquee_exterior.png',
  'samana wedding hall': 'assets/images/halls/samana_hall.webp',
};

String resolveHallImage(
  String hallName, {
  String? imageUrl,
}) {
  final savedImageUrl = imageUrl?.trim() ?? '';
  if (savedImageUrl.isNotEmpty) return savedImageUrl;

  return _hallImageAssets[hallName.trim().toLowerCase()] ?? '';
}
