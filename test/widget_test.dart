import 'package:brick_code_app/models/brick_part.dart';
import 'package:brick_code_app/models/part_geometry.dart';
import 'package:brick_code_app/services/gobricks_api.dart';
import 'package:brick_code_app/services/part_recognition_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('GoBricksApi.normalizeQueryId', () {
    test('normalizes GDS variants correctly', () {
      expect(GoBricksApi.normalizeQueryId('gds542'), 'GDS-542');
      expect(GoBricksApi.normalizeQueryId('GDS-542-080'), 'GDS-542');
      expect(GoBricksApi.normalizeQueryId(' gds 502 '), 'GDS-502');
      expect(GoBricksApi.normalizeQueryId('3001'), '3001');
    });
  });

  group('PartGeometry.fromPart', () {
    test('parses 2x4 brick dimensions correctly', () {
      const part = BrickPart(
        legoId: '3001',
        gdsId: 'GDS-542',
        productId: '542',
        nameZh: '2x4 砖',
        nameEn: 'Brick 2 x 4',
        category: '基础砖',
      );
      final geo = PartGeometry.fromPart(part);
      expect(geo.kind, PartShapeKind.brick);
      expect(geo.widthStuds, 2);
      expect(geo.lengthStuds, 4);
      expect(geo.heightPlates, 3);
      expect(geo.widthMm, closeTo(16.0, 0.001));
      expect(geo.lengthMm, closeTo(32.0, 0.001));
      expect(geo.heightMm, closeTo(9.6, 0.001));
      expect(geo.hasTopStuds, true);
    });

    test('parses 1x2 plate and tile dimensions correctly', () {
      const plate = BrickPart(
        legoId: '3023',
        gdsId: 'GDS-502',
        productId: '502',
        nameZh: '1x2 板',
        nameEn: 'Plate 1 x 2',
        category: '基础板',
      );
      final pGeo = PartGeometry.fromPart(plate);
      expect(pGeo.kind, PartShapeKind.plate);
      expect(pGeo.heightPlates, 1);
      expect(pGeo.heightMm, 3.2);
      expect(pGeo.hasTopStuds, true);

      const tile = BrickPart(
        legoId: '3069b',
        gdsId: 'GDS-566',
        productId: '566',
        nameZh: '1x2 光面板',
        nameEn: 'Tile 1 x 2',
        category: '基础板',
      );
      final tGeo = PartGeometry.fromPart(tile);
      expect(tGeo.kind, PartShapeKind.tile);
      expect(tGeo.hasTopStuds, false);
    });

    test('parses technic brick, axle, and gear correctly', () {
      const tech = BrickPart(
        legoId: '3700',
        gdsId: 'GDS-692',
        productId: '692',
        nameZh: '1x2 单孔砖',
        nameEn: 'Technic Brick 1 x 2',
        category: '科技砖',
      );
      final tg = PartGeometry.fromPart(tech);
      expect(tg.kind, PartShapeKind.technicBrick);
      expect(tg.holesCount, 1);

      const axle = BrickPart(
        legoId: '3705',
        gdsId: 'GDS-756',
        productId: '756',
        nameZh: '4L 十字轴',
        nameEn: 'Technic Axle 4',
        category: '轴栓连',
      );
      final ag = PartGeometry.fromPart(axle);
      expect(ag.kind, PartShapeKind.axle);
      expect(ag.axleLength, 4);

      const gear = BrickPart(
        legoId: '3647',
        gdsId: 'GDS-788',
        productId: '788',
        nameZh: '8齿齿轮',
        nameEn: 'Technic Gear 8 Tooth',
        category: '齿轮',
      );
      final gg = PartGeometry.fromPart(gear);
      expect(gg.kind, PartShapeKind.gear);
      expect(gg.gearTeeth, 8);
    });
  });

  group('BrickPart image URLs', () {
    test('generates GoBricks and Rebrickable URLs for selected colors', () {
      const part = BrickPart(
        legoId: '3001',
        gdsId: 'GDS-542',
        productId: '542',
        nameZh: '2x4 砖',
        nameEn: 'Brick 2 x 4',
        category: '基础砖',
        defaultColorId: '080',
      );
      expect(
        part.gobricksImageUrl('010'),
        'https://image.gobricks.cn/newproducts/010/542.png',
      );
      expect(
        part.rebrickableImageUrl('4'),
        'https://cdn.rebrickable.com/media/parts/ldraw/4/3001.png',
      );
      expect(part.fullGdsCode('010'), 'GDS-542-010');
    });
  });

  group('PartRecognitionService', () {
    test('extracts GDS and LEGO codes including embossed OCR typos', () {
      const sample = 'LEGO © 3OO1  GDS-542-080  3023  15068b  gds 509';
      final codes = PartRecognitionService.extractPartCodes(sample);
      expect(codes, contains('GDS-542'));
      expect(codes, contains('GDS-509'));
      expect(codes, contains('3023'));
      expect(codes, contains('15068b'));
      expect(codes, contains('3001'));
    });

    test('matches closest GoBricks color accurately', () {
      final palette = [
        const BrickColor(
          gds: '010',
          lego: '21',
          bl: '5',
          ldr: '4',
          nameZh: '亮红色',
          nameEn: 'Red',
          lddName: 'Bright Red',
          hex: '#C91A09',
          isTrans: false,
          group: '红粉系',
        ),
        const BrickColor(
          gds: '050',
          lego: '23',
          bl: '7',
          ldr: '1',
          nameZh: '亮蓝色',
          nameEn: 'Blue',
          lddName: 'Bright Blue',
          hex: '#0055BF',
          isTrans: false,
          group: '蓝色系',
        ),
      ];
      final matched = PartRecognitionService.matchClosestColor(
        const Color(0xFFD02010),
        palette,
      );
      expect(matched.gds, '010');
    });
  });
}
