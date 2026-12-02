import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class Tracks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get albumId => text().nullable()();
  TextColumn get streamUrl => text().nullable()();
  TextColumn get localPath => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get licenseUrl => text().nullable()();
  BoolColumn get downloaded => boolean().withDefault(const Constant(false))();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Albums extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Artists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get artworkUrl => text().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Playlists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PlaylistTracks extends Table {
  TextColumn get playlistId => text()();
  TextColumn get trackId => text()();
  IntColumn get position => integer()();
  @override
  Set<Column<Object>> get primaryKey => {playlistId, trackId};
}

class Downloads extends Table {
  TextColumn get trackId => text()();
  TextColumn get filePath => text()();
  IntColumn get bytes => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('complete'))();
  @override
  Set<Column<Object>> get primaryKey => {trackId};
}

class PlayHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get trackId => text()();
  DateTimeColumn get playedAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get playedSeconds => integer().withDefault(const Constant(0))();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Tracks, Albums, Artists, Playlists, PlaylistTracks, Downloads, PlayHistory, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());
  @override
  int get schemaVersion => 1;
}

LazyDatabase _openConnection() => LazyDatabase(() async {
  final directory = await getApplicationDocumentsDirectory();
  final file = File(p.join(directory.path, 'bluetune.sqlite'));
  return NativeDatabase.createInBackground(file);
});
