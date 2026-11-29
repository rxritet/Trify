import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'auth_exceptions.dart';
import '../domain/app_user.dart';

class UserRepository {
  UserRepository._(this._database);
  final Database _database;

  static Future<UserRepository> open() async {
    final database = await openDatabase(
      join(await getDatabasesPath(), 'trify.db'),
      version: 1,
      onCreate: (db, _) => db.execute('''CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL,
        created_at TEXT NOT NULL)'''),
    );
    return UserRepository._(database);
  }

  Future<AppUser?> signIn({
    required String email,
    required String password,
  }) async {
    final rows = await _database.rawQuery(
      'SELECT id, name, email, created_at FROM users WHERE lower(email) = lower(?) AND password_hash = ?',
      [email.trim(), _hash(password)],
    );
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final id = await _database.rawInsert(
        'INSERT INTO users (name, email, password_hash, created_at) VALUES (?, ?, ?, ?)',
        [
          name.trim(),
          email.trim().toLowerCase(),
          _hash(password),
          DateTime.now().toIso8601String(),
        ],
      );
      final rows = await _database.rawQuery(
        'SELECT id, name, email, created_at FROM users WHERE id = ?',
        [id],
      );
      return AppUser.fromMap(rows.single);
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw const EmailAlreadyRegisteredException();
      }
      rethrow;
    }
  }

  Future<AppUser> updateProfile(int id, String name, String email) async {
    try {
      await _database.update(
        'users',
        {'name': name.trim(), 'email': email.trim().toLowerCase()},
        where: 'id = ?',
        whereArgs: [id],
      );
      final rows = await _database.query(
        'users',
        columns: ['id', 'name', 'email', 'created_at'],
        where: 'id = ?',
        whereArgs: [id],
      );
      if (rows.isEmpty) throw StateError('Пользователь не найден');
      return AppUser.fromMap(rows.single);
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw const EmailAlreadyRegisteredException();
      }
      rethrow;
    }
  }

  static String _hash(String value) =>
      sha256.convert(utf8.encode(value)).toString();
}
