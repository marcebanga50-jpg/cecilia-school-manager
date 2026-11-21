
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final databasesPath = await getDatabasesPath();
    final path = p.join(databasesPath, 'cecilia_school_manager.db');

    _database = await openDatabase(
      path,
      version: 1,
      onCreate: _createDatabase,
    );

    return _database!;
  }

  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE students (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        matricule TEXT NOT NULL UNIQUE,
        nom TEXT NOT NULL,
        prenom TEXT NOT NULL,
        sexe TEXT NOT NULL,
        date_naissance TEXT NOT NULL,
        classe TEXT NOT NULL,
        nom_parent TEXT NOT NULL,
        telephone_parent TEXT NOT NULL,
        adresse TEXT NOT NULL DEFAULT '',
        date_inscription TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_sequences (
        name TEXT PRIMARY KEY,
        value INTEGER NOT NULL
      )
    ''');

    await db.insert('app_sequences', {
      'name': 'student',
      'value': 0,
    });
  }

  Future<String> createStudentMatricule() async {
    final db = await database;
    final year = DateTime.now().year;

    return db.transaction((txn) async {
      final result = await txn.query(
        'app_sequences',
        where: 'name = ?',
        whereArgs: ['student'],
        limit: 1,
      );

      final current = result.isEmpty
          ? 0
          : result.first['value'] as int;

      final next = current + 1;

      await txn.insert(
        'app_sequences',
        {'name': 'student', 'value': next},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      return 'CEC-$year-${next.toString().padLeft(4, '0')}';
    });
  }

  Future<int> insertStudent(Map<String, dynamic> student) async {
    final db = await database;
    return db.insert(
      'students',
      student,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<List<Map<String, dynamic>>> getAllStudents() async {
    final db = await database;
    return db.query(
      'students',
      orderBy: 'nom ASC, prenom ASC',
    );
  }

  Future<int> updateStudent(
    String matricule,
    Map<String, dynamic> student,
  ) async {
    final db = await database;
    return db.update(
      'students',
      student,
      where: 'matricule = ?',
      whereArgs: [matricule],
    );
  }

  Future<int> deleteStudent(String matricule) async {
    final db = await database;
    return db.delete(
      'students',
      where: 'matricule = ?',
      whereArgs: [matricule],
    );
  }

  Future<int> countStudents() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM students',
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }
}

