import 'package:material_ui/material_ui.dart';

class BrickPart {
  final String legoId;
  final String gdsId;
  final String productId;
  final List<String> aliases;
  final String nameZh;
  final String nameEn;
  final String category;
  final String lddCode;
  final double price;
  final double weight;
  final String defaultColorId;
  final String imageUrl;
  final int inventory;
  final String shelfState;
  final bool isOnlineResult;

  const BrickPart({
    required this.legoId,
    required this.gdsId,
    required this.productId,
    this.aliases = const [],
    required this.nameZh,
    required this.nameEn,
    required this.category,
    this.lddCode = '',
    this.price = 0,
    this.weight = 0,
    this.defaultColorId = '080',
    this.imageUrl = '',
    this.inventory = 0,
    this.shelfState = 'ON_SHELF',
    this.isOnlineResult = false,
  });

  factory BrickPart.fromJson(
    Map<String, dynamic> json, {
    bool isOnline = false,
  }) {
    final aliasesRaw = json['aliases'];
    final aliases = aliasesRaw is List
        ? aliasesRaw.map((e) => e.toString()).toList()
        : const <String>[];
    return BrickPart(
      legoId: (json['legoId'] ?? '').toString(),
      gdsId: (json['gdsId'] ?? '').toString(),
      productId: (json['productId'] ?? '').toString(),
      aliases: aliases,
      nameZh: (json['nameZh'] ?? '').toString(),
      nameEn: (json['nameEn'] ?? '').toString(),
      category: (json['category'] ?? '其他').toString(),
      lddCode: (json['lddCode'] ?? '').toString(),
      price: (json['price'] is num)
          ? (json['price'] as num).toDouble()
          : double.tryParse('${json['price']}') ?? 0,
      weight: (json['weight'] is num)
          ? (json['weight'] as num).toDouble()
          : double.tryParse('${json['weight']}') ?? 0,
      defaultColorId: (json['defaultColorId'] ?? '080').toString().padLeft(
        3,
        '0',
      ),
      imageUrl: (json['imageUrl'] ?? '').toString(),
      inventory: (json['inventory'] is num)
          ? (json['inventory'] as num).toInt()
          : int.tryParse('${json['inventory']}') ?? 0,
      shelfState: (json['shelfState'] ?? 'ON_SHELF').toString(),
      isOnlineResult: isOnline || json['isOnlineResult'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'legoId': legoId,
    'gdsId': gdsId,
    'productId': productId,
    'aliases': aliases,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'category': category,
    'lddCode': lddCode,
    'price': price,
    'weight': weight,
    'defaultColorId': defaultColorId,
    'imageUrl': imageUrl,
    'inventory': inventory,
    'shelfState': shelfState,
    'isOnlineResult': isOnlineResult,
  };

  /// GoBricks official PNG render for a given 3-digit GoBricks color code.
  String gobricksImageUrl([String? gdsColorCode]) {
    final c = (gdsColorCode == null || gdsColorCode.isEmpty || gdsColorCode == 'xxx')
        ? defaultColorId
        : gdsColorCode.padLeft(3, '0');
    if (productId.isNotEmpty) {
      return 'https://image.gobricks.cn/newproducts/$c/$productId.png';
    }
    return imageUrl;
  }

  /// Rebrickable LDraw 3D render URL for a given LDraw color code.
  String rebrickableImageUrl([String ldrColorCode = '0']) {
    final c = ldrColorCode.isEmpty ? '0' : ldrColorCode;
    return 'https://cdn.rebrickable.com/media/parts/ldraw/$c/$legoId.png';
  }

  String fullGdsCode(String gdsColorCode) {
    final c = (gdsColorCode.isEmpty || gdsColorCode == 'xxx')
        ? defaultColorId
        : gdsColorCode.padLeft(3, '0');
    return '$gdsId-$c';
  }

  bool get isOnShelf => shelfState.toUpperCase() == 'ON_SHELF';

  String get displayName => nameZh.isNotEmpty ? nameZh : nameEn;
}

class BrickColor {
  final String gds;
  final String lego;
  final String bl;
  final String ldr;
  final String nameZh;
  final String nameEn;
  final String lddName;
  final String hex;
  final bool isTrans;
  final String group;

  const BrickColor({
    required this.gds,
    required this.lego,
    required this.bl,
    required this.ldr,
    required this.nameZh,
    required this.nameEn,
    required this.lddName,
    required this.hex,
    required this.isTrans,
    required this.group,
  });

  factory BrickColor.fromJson(Map<String, dynamic> json) => BrickColor(
    gds: (json['gds'] ?? '').toString(),
    lego: (json['lego'] ?? '').toString(),
    bl: (json['bl'] ?? '').toString(),
    ldr: (json['ldr'] ?? '0').toString(),
    nameZh: (json['nameZh'] ?? '').toString(),
    nameEn: (json['nameEn'] ?? '').toString(),
    lddName: (json['lddName'] ?? '').toString(),
    hex: (json['hex'] ?? '#808080').toString(),
    isTrans: json['isTrans'] == true,
    group: (json['group'] ?? '中性色').toString(),
  );

  Color get color {
    final cleaned = hex.replaceAll('#', '').trim();
    final value = int.tryParse(cleaned, radix: 16) ?? 0x808080;
    return Color(isTrans ? (0xB8000000 | value) : (0xFF000000 | value));
  }

  Color get solidColor {
    final cleaned = hex.replaceAll('#', '').trim();
    final value = int.tryParse(cleaned, radix: 16) ?? 0x808080;
    return Color(0xFF000000 | value);
  }

  bool get needsDarkBorder {
    final c = solidColor;
    final luminance = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
    return luminance > 0.82;
  }
}

class SavedBlueprint {
  final String id;
  final String title;
  final String filePath;
  final String fileType; // 'pdf' or 'image'
  final String linkedPartId; // optional GDS ID or LEGO ID
  final String createdAt;

  const SavedBlueprint({
    required this.id,
    required this.title,
    required this.filePath,
    required this.fileType,
    this.linkedPartId = '',
    required this.createdAt,
  });

  bool get isPdf => fileType.toLowerCase() == 'pdf';

  factory SavedBlueprint.fromJson(Map<String, dynamic> json) => SavedBlueprint(
    id: (json['id'] ?? '').toString(),
    title: (json['title'] ?? '').toString(),
    filePath: (json['filePath'] ?? '').toString(),
    fileType: (json['fileType'] ?? 'image').toString(),
    linkedPartId: (json['linkedPartId'] ?? '').toString(),
    createdAt: (json['createdAt'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'filePath': filePath,
    'fileType': fileType,
    'linkedPartId': linkedPartId,
    'createdAt': createdAt,
  };
}
