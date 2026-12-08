import 'package:material_ui/material_ui.dart';

class PlanivroAppearance {
  const PlanivroAppearance(
    this.id,
    this.name,
    this.description,
    this.accent,
    this.colors, {
    required this.dragAccent,
    this.imageAsset,
  });

  final String id;
  final String name;
  final String description;
  final Color accent;
  final List<Color> colors;
  final ({Color light, Color dark}) dragAccent;
  final String? imageAsset;

  // Completion is part of each illustrated world's palette, not a global green.
  Color get completionAccent => Color(switch (id) {
    'creative' => 0xFF55518B,
    'sakura' => 0xFF526F65,
    'cozy_cat' => 0xFF946044,
    'star_train' => 0xFF82613C,
    'summer_coast' => 0xFF9C5C51,
    'forest_library' => 0xFF536D3D,
    'lantern_city' => 0xFF477775,
    'floating_islands' => 0xFF626C9A,
    'candy_garden' => 0xFF985879,
    'winter_cabin' => 0xFF906448,
    'watercolor_mountains' => 0xFF656E50,
    'naruto_dawn' => 0xFF9B592F,
    'anime_tide' => 0xFFA15749,
    'glass_tide' => 0xFF526F8B,
    _ => 0xFF55518B,
  });

  Color get coverTone => Color(switch (id) {
    'creative' => 0xFF586CB2,
    'sakura' => 0xFF694C67,
    'cozy_cat' => 0xFF686047,
    'star_train' => 0xFF233F68,
    'summer_coast' => 0xFF245963,
    'forest_library' => 0xFF3F5942,
    'lantern_city' => 0xFF473747,
    'floating_islands' => 0xFF3A5777,
    'candy_garden' => 0xFF705376,
    'winter_cabin' => 0xFF405364,
    'watercolor_mountains' => 0xFF495E64,
    'naruto_dawn' => 0xFF635047,
    'anime_tide' => 0xFF305964,
    'glass_tide' => 0xFF425B76,
    _ => 0xFF586CB2,
  });

  double get controlRadius => switch (id) {
    'glass_tide' => 24,
    'sakura' || 'cozy_cat' || 'candy_garden' => 18,
    'star_train' || 'lantern_city' || 'naruto_dawn' => 10,
    _ => 14,
  };

  static PlanivroAppearance find(String id) =>
      appearances.where((item) => item.id == id).firstOrNull ??
      appearances.first;

  static bool contains(String id) => appearances.any((item) => item.id == id);
}

const appearances = [
  PlanivroAppearance(
    'creative',
    'Творческая неделя',
    'Кобальт, абрикос и мягкая мята',
    Color(0xFF3553D8),
    [
      Color(0xFFCE8052),
      Color(0xFF589779),
      Color(0xFF9A7BBF),
      Color(0xFF4268C8),
    ],
    dragAccent: (light: Color(0xFF304BC5), dark: Color(0xFF9BAEFF)),
  ),
  PlanivroAppearance(
    'sakura',
    'Сад сакуры',
    'Лепестки, чай и весенний свет',
    Color(0xFF9B3D70),
    [
      Color(0xFFD277A1),
      Color(0xFF759E92),
      Color(0xFF9B83B9),
      Color(0xFFBB826F),
    ],
    dragAccent: (light: Color(0xFF8B2D5E), dark: Color(0xFFFFA8CD)),
    imageAsset: 'assets/themes/sakura.png',
  ),
  PlanivroAppearance(
    'cozy_cat',
    'Кот и тихое утро',
    'Уютное окно и тёплые оттенки',
    Color(0xFF805231),
    [
      Color(0xFFC18D59),
      Color(0xFF8F9D73),
      Color(0xFFB18B9C),
      Color(0xFF6C91A4),
    ],
    dragAccent: (light: Color(0xFF794421), dark: Color(0xFFF6BB84)),
    imageAsset: 'assets/themes/cozy_cat.png',
  ),
  PlanivroAppearance(
    'star_train',
    'Звёздный экспресс',
    'Ночное путешествие среди созвездий',
    Color(0xFF4D4D9C),
    [
      Color(0xFF8683C9),
      Color(0xFF5A9CA5),
      Color(0xFFC38DA9),
      Color(0xFFAD9D69),
    ],
    dragAccent: (light: Color(0xFF424391), dark: Color(0xFFB4B8FF)),
    imageAsset: 'assets/themes/star_train.png',
  ),
  PlanivroAppearance(
    'summer_coast',
    'Лето у моря',
    'Бирюза, песок и солнечные планы',
    Color(0xFF176D7D),
    [
      Color(0xFF5FA4B2),
      Color(0xFFD0A06F),
      Color(0xFF88A77F),
      Color(0xFFB7869B),
    ],
    dragAccent: (light: Color(0xFF145B72), dark: Color(0xFF82D9EC)),
    imageAsset: 'assets/themes/summer_coast.png',
  ),
  PlanivroAppearance(
    'forest_library',
    'Лесная библиотека',
    'Зелень, книги и немного волшебства',
    Color(0xFF356748),
    [
      Color(0xFF6C9875),
      Color(0xFFBC986B),
      Color(0xFF8A8EB1),
      Color(0xFFA77F7A),
    ],
    dragAccent: (light: Color(0xFF315B3A), dark: Color(0xFFAADE9E)),
    imageAsset: 'assets/themes/forest_library.png',
  ),
  PlanivroAppearance(
    'lantern_city',
    'Город фонариков',
    'Вечерние огни и глубокие чернила',
    Color(0xFF9B4B37),
    [
      Color(0xFFCF8864),
      Color(0xFF7B82AD),
      Color(0xFF6C9A97),
      Color(0xFFAD809F),
    ],
    dragAccent: (light: Color(0xFF8B3E2B), dark: Color(0xFFFFA989)),
    imageAsset: 'assets/themes/lantern_city.png',
  ),
  PlanivroAppearance(
    'floating_islands',
    'Острова в облаках',
    'Лёгкое небо и простор для идей',
    Color(0xFF496BA0),
    [
      Color(0xFF7AA2C9),
      Color(0xFF8DAD88),
      Color(0xFFBF95AE),
      Color(0xFFC5A873),
    ],
    dragAccent: (light: Color(0xFF355B8C), dark: Color(0xFFA9D4FF)),
    imageAsset: 'assets/themes/floating_islands.png',
  ),
  PlanivroAppearance(
    'candy_garden',
    'Конфетный сад',
    'Весёлые оттенки и сказочный пейзаж',
    Color(0xFF9C3D79),
    [
      Color(0xFFC878A8),
      Color(0xFF7CA79A),
      Color(0xFF9C8DCB),
      Color(0xFFCD9D68),
    ],
    dragAccent: (light: Color(0xFF8A317B), dark: Color(0xFFF4AAE8)),
    imageAsset: 'assets/themes/candy_garden.png',
  ),
  PlanivroAppearance(
    'winter_cabin',
    'Зимний домик',
    'Снег снаружи, тёплый свет внутри',
    Color(0xFF426B87),
    [
      Color(0xFF7D9DB3),
      Color(0xFFBC936F),
      Color(0xFF8E9F8D),
      Color(0xFFA18DAD),
    ],
    dragAccent: (light: Color(0xFF335775), dark: Color(0xFFBCD9EE)),
    imageAsset: 'assets/themes/winter_cabin.png',
  ),
  PlanivroAppearance(
    'watercolor_mountains',
    'Акварельные горы',
    'Туман, горные линии и свежий воздух',
    Color(0xFF526E75),
    [
      Color(0xFF7CA1A4),
      Color(0xFFB29CA8),
      Color(0xFFA6AA83),
      Color(0xFF8F9AB5),
    ],
    dragAccent: (light: Color(0xFF455C51), dark: Color(0xFFBDE0C5)),
    imageAsset: 'assets/themes/watercolor_mountains.png',
  ),
  PlanivroAppearance(
    'naruto_dawn',
    'Naruto · Рассвет Конохи',
    'Тёплый янтарь, чернила и путь ниндзя',
    Color(0xFF994513),
    [
      Color(0xFFE49A44),
      Color(0xFF679A8B),
      Color(0xFF8B83A8),
      Color(0xFF6586A6),
    ],
    dragAccent: (light: Color(0xFF863C0D), dark: Color(0xFFFFC263)),
    imageAsset: 'assets/themes/naruto_dawn.png',
  ),
  PlanivroAppearance(
    'anime_tide',
    'Аниме · Навстречу океану',
    'Морской ветер, коралл и большие планы',
    Color(0xFF176C7B),
    [
      Color(0xFF59A4AA),
      Color(0xFFC6826D),
      Color(0xFF8A93BA),
      Color(0xFF88A280),
    ],
    dragAccent: (light: Color(0xFF155E5D), dark: Color(0xFF85DFC9)),
    imageAsset: 'assets/themes/anime_tide.png',
  ),
  PlanivroAppearance(
    'glass_tide',
    'Глубина стекла',
    'Преломления, прохладный свет и прозрачные слои',
    Color(0xFF315F8D),
    [
      Color(0xFF7A9EBC),
      Color(0xFF92AEA9),
      Color(0xFF9D9BBA),
      Color(0xFFB89B85),
    ],
    dragAccent: (light: Color(0xFF2C5081), dark: Color(0xFFA5C7F9)),
    imageAsset: 'assets/themes/glass_tide.png',
  ),
];
