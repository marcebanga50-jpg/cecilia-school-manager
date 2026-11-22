
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _database;

  static const String _databaseName = 'cecilia_school_manager.db';
  static const int _databaseVersion = 1;

  static const Set<String> _allowedTables = {
    'classes',
    'students',
    'teachers',
    'subjects',
    'attendance',
    'grades',
    'payments',
    'staff',
    'discipline',
  };

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final bool isDesktop =
        !kIsWeb &&
        (Platform.isWindows ||
            Platform.isLinux ||
            Platform.isMacOS);

    if (isDesktop) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final String databasePath;

    if (isDesktop) {
      final directory = await getApplicationSupportDirectory();
      await directory.create(recursive: true);
      databasePath = p.join(directory.path, _databaseName);
    } else {
      final directory = await getDatabasesPath();
      databasePath = p.join(directory, _databaseName);
    }

    return openDatabase(
      databasePath,
      version: _databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
    );
  }

  Future<void> _createDatabase(
    Database db,
    int version,
  ) async {
    await db.execute('''
      CREATE TABLE classes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        class_name TEXT NOT NULL,
        level TEXT,
        academic_year TEXT,
        room TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE teachers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        gender TEXT,
        phone TEXT,
        email TEXT,
        specialty TEXT,
        address TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE students (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        matricule TEXT NOT NULL UNIQUE,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        gender TEXT,
        birth_date TEXT,
        class_id INTEGER,
        parent_name TEXT,
        parent_phone TEXT,
        address TEXT,
        enrollment_date TEXT,
        status TEXT DEFAULT 'active',
        created_at TEXT NOT NULL,
        FOREIGN KEY (class_id)
          REFERENCES classes(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE subjects (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject_name TEXT NOT NULL,
        coefficient REAL DEFAULT 1,
        class_id INTEGER,
        teacher_id INTEGER,
        created_at TEXT NOT NULL,
        FOREIGN KEY (class_id)
          REFERENCES classes(id)
          ON DELETE SET NULL,
        FOREIGN KEY (teacher_id)
          REFERENCES teachers(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE attendance (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        student_id INTEGER NOT NULL,
        attendance_date TEXT NOT NULL,
        status TEXT NOT NULL,
        remark TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (student_id)
          REFERENCES students(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE grades (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        student_id INTEGER NOT NULL,
        subject_id INTEGER,
        exam_name TEXT NOT NULL,
        score REAL NOT NULL,
        coefficient REAL DEFAULT 1,
        appreciation TEXT,
        exam_date TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (student_id)
          REFERENCES students(id)
          ON DELETE CASCADE,
        FOREIGN KEY (subject_id)
          REFERENCES subjects(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        student_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        payment_type TEXT,
        payment_method TEXT,
        reference TEXT,
        payment_date TEXT NOT NULL,
        remark TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (student_id)
          REFERENCES students(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE staff (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        position TEXT,
        phone TEXT,
        email TEXT,
        salary REAL DEFAULT 0,
        status TEXT DEFAULT 'active',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE discipline (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        student_id INTEGER NOT NULL,
        incident_date TEXT NOT NULL,
        incident_type TEXT,
        description TEXT,
        decision TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (student_id)
          REFERENCES students(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_students_class ON students(class_id)',
    );

    await db.execute(
      'CREATE INDEX idx_attendance_date ON attendance(attendance_date)',
    );

    await db.execute(
      'CREATE INDEX idx_grades_student ON grades(student_id)',
    );

    await db.execute(
      'CREATE INDEX idx_payments_student ON payments(student_id)',
    );
  }

  // Ajouter un enregistrement.
  Future<int> insert(
    String table,
    Map<String, Object?> values,
  ) async {
    _checkTable(table);
    final db = await database;

    final data = Map<String, Object?>.from(values);
    data['created_at'] ??= DateTime.now().toIso8601String();

    return db.insert(
      table,
      data,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  // Lire tous les enregistrements.
  Future<List<Map<String, Object?>>> getAll(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
  }) async {
    _checkTable(table);
    final db = await database;

    return db.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );
  }

  // Modifier un enregistrement.
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    required String where,
    required List<Object?> whereArgs,
  }) async {
    _checkTable(table);
    final db = await database;

    return db.update(
      table,
      values,
      where: where,
      whereArgs: whereArgs,
    );
  }

  // Supprimer un enregistrement.
  Future<int> delete(
    String table, {
    required String where,
    required List<Object?> whereArgs,
  }) async {
    _checkTable(table);
    final db = await database;

    return db.delete(
      table,
      where: where,
      whereArgs: whereArgs,
    );
  }

  // Compter les enregistrements.
  Future<int> count(String table) async {
    _checkTable(table);
    final db = await database;

    final result = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM $table',
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  void _checkTable(String table) {
    if (!_allowedTables.contains(table)) {
      throw ArgumentError('Table non autorisée : $table');
    }
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}

