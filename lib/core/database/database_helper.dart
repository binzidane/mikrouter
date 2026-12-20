import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../../models/router_model.dart';
import '../../models/voucher_batch_model.dart';
import '../../models/template_settings_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('mikrotik_vouchers_v3.db');
    return _database!;
  }

  Future<String> get dbFilePath async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'mikrotik_vouchers_v3.db');
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          try {
            await db.execute('ALTER TABLE template_settings ADD COLUMN pdf_margin REAL NOT NULL DEFAULT 10.0');
          } catch (_) {}
        }
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE routers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        host TEXT NOT NULL,
        port INTEGER NOT NULL DEFAULT 8728,
        use_ssl INTEGER NOT NULL DEFAULT 0,
        username TEXT NOT NULL,
        password TEXT NOT NULL,
        hotspot_domain TEXT NOT NULL,
        detected_version TEXT,
        major_version INTEGER,
        is_default INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE batches (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        router_id INTEGER NOT NULL,
        router_name TEXT NOT NULL,
        service_type TEXT NOT NULL DEFAULT 'hotspot',
        batch_comment TEXT NOT NULL,
        profile_name TEXT NOT NULL,
        price TEXT,
        validity_label TEXT,
        count INTEGER NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE vouchers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        batch_id INTEGER NOT NULL,
        username TEXT NOT NULL,
        password TEXT NOT NULL,
        FOREIGN KEY (batch_id) REFERENCES batches (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE template_settings (
        id INTEGER PRIMARY KEY,
        network_name TEXT NOT NULL,
        support_phone TEXT,
        footer_note TEXT,
        logo_path TEXT,
        show_qr_code INTEGER NOT NULL DEFAULT 1,
        pdf_columns INTEGER NOT NULL DEFAULT 4,
        pdf_rows INTEGER NOT NULL DEFAULT 10,
        pdf_theme INTEGER NOT NULL DEFAULT 1,
        pdf_margin REAL NOT NULL DEFAULT 10.0,
        thermal_paper_width INTEGER NOT NULL DEFAULT 58
      )
    ''');

    await db.insert('template_settings', TemplateSettings().toMap());
  }

  /// إنشاء نسخة احتياطية لقاعدة البيانات في مجلد المستندات/المؤقت
  Future<File> createBackupFile() async {
    final srcPath = await dbFilePath;
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final backupFile = File(join(dir.path, 'mikrouter_backup_$stamp.db'));
    return await File(srcPath).copy(backupFile.path);
  }

  Future<void> closeAndReset() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  Future<int> insertRouter(RouterModel router) async {
    final db = await database;
    if (router.isDefault) {
      await db.update('routers', {'is_default': 0});
    }
    return await db.insert('routers', router.toMap());
  }

  Future<int> updateRouter(RouterModel router) async {
    final db = await database;
    if (router.isDefault) {
      await db.update('routers', {'is_default': 0});
    }
    return await db.update(
      'routers',
      router.toMap(),
      where: 'id = ?',
      whereArgs: [router.id],
    );
  }

  Future<List<RouterModel>> getAllRouters() async {
    final db = await database;
    final maps = await db.query('routers', orderBy: 'is_default DESC, id DESC');
    return maps.map((e) => RouterModel.fromMap(e)).toList();
  }

  Future<RouterModel?> getDefaultRouter() async {
    final db = await database;
    final maps = await db.query('routers', where: 'is_default = 1', limit: 1);
    if (maps.isNotEmpty) return RouterModel.fromMap(maps.first);
    final all = await getAllRouters();
    return all.isNotEmpty ? all.first : null;
  }

  Future<int> deleteRouter(int id) async {
    final db = await database;
    return await db.delete('routers', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> saveBatchWithVouchers(
      VoucherBatch batch, List<VoucherItem> vouchers) async {
    final db = await database;
    return await db.transaction((txn) async {
      final batchId = await txn.insert('batches', batch.toMap());
      final batchOps = txn.batch();
      for (final v in vouchers) {
        batchOps.insert('vouchers', {
          'batch_id': batchId,
          'username': v.username,
          'password': v.password,
        });
      }
      await batchOps.commit(noResult: true);
      return batchId;
    });
  }

  Future<List<VoucherBatch>> getAllBatches({int? routerId}) async {
    final db = await database;
    final maps = await db.query(
      'batches',
      where: routerId != null ? 'router_id = ?' : null,
      whereArgs: routerId != null ? [routerId] : null,
      orderBy: 'id DESC',
    );
    return maps.map((e) => VoucherBatch.fromMap(e)).toList();
  }

  Future<VoucherBatch?> getBatchWithItems(int batchId) async {
    final db = await database;
    final batchMaps =
        await db.query('batches', where: 'id = ?', whereArgs: [batchId]);
    if (batchMaps.isEmpty) return null;

    final voucherMaps = await db.query(
      'vouchers',
      where: 'batch_id = ?',
      whereArgs: [batchId],
      orderBy: 'id ASC',
    );
    final items = voucherMaps.map((e) => VoucherItem.fromMap(e)).toList();
    return VoucherBatch.fromMap(batchMaps.first, items: items);
  }

  Future<int> deleteBatchLocal(int batchId) async {
    final db = await database;
    return await db.delete('batches', where: 'id = ?', whereArgs: [batchId]);
  }

  Future<TemplateSettings> getTemplateSettings() async {
    final db = await database;
    final maps = await db.query('template_settings', where: 'id = 1');
    if (maps.isNotEmpty) {
      return TemplateSettings.fromMap(maps.first);
    }
    return TemplateSettings();
  }

  Future<void> saveTemplateSettings(TemplateSettings settings) async {
    final db = await database;
    await db.update(
      'template_settings',
      settings.toMap(),
      where: 'id = 1',
    );
  }
}
