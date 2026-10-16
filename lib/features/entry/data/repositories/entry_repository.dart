import '../../../../core/database/local_database.dart';
import '../../domain/models/day_entry.dart';

class EntryRepository {
  final LocalDatabase _localDB;

  EntryRepository({LocalDatabase? localDB})
      : _localDB = localDB ?? LocalDatabase.instance;

  Future<List<DayEntry>> getAllEntries() => _localDB.getAllEntries();

  Future<DayEntry?> getEntryByDate(String date) => _localDB.getEntryByDate(date);

  Future<void> saveEntry(DayEntry entry) {
    final updated = entry.copyWith(
      isSynced: false,
      updatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    return _localDB.upsertEntry(updated);
  }

  Future<void> deleteEntry(String date) => _localDB.deleteEntry(date);
}
