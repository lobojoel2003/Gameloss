/// SQLite schema and migrations.
library;

import 'package:sqflite_common/sqlite_api.dart';

/// Current schema version. Add a migration step when bumping it.
const schemaVersion = 1;

const _schemaV1 = <String>[
  '''
  CREATE TABLE ranch_profile (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    owner_name TEXT,
    operation_name TEXT,
    address TEXT,
    phone TEXT,
    email TEXT,
    brand TEXT,
    default_state TEXT,
    reminders_enabled INTEGER NOT NULL DEFAULT 1
  )''',
  '''
  CREATE TABLE agency_contacts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    state_code TEXT NOT NULL,
    name TEXT NOT NULL,
    role TEXT,
    phone TEXT,
    email TEXT
  )''',
  '''
  CREATE TABLE herds (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    species TEXT NOT NULL,
    season_year INTEGER NOT NULL,
    state_code TEXT,
    allotment TEXT,
    open_range INTEGER NOT NULL DEFAULT 1,
    normal_loss_pct REAL,
    reference_weight_lb REAL,
    notes TEXT,
    archived INTEGER NOT NULL DEFAULT 0
  )''',
  '''
  CREATE TABLE herd_counts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    herd_id INTEGER NOT NULL REFERENCES herds(id) ON DELETE CASCADE,
    counted_on TEXT NOT NULL,
    kind TEXT NOT NULL,
    adults INTEGER NOT NULL DEFAULT 0,
    young INTEGER NOT NULL DEFAULT 0,
    young_avg_weight_lb REAL,
    adult_avg_weight_lb REAL,
    notes TEXT
  )''',
  'CREATE INDEX herd_counts_herd ON herd_counts(herd_id, counted_on)',
  '''
  CREATE TABLE losses (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    title TEXT NOT NULL,
    kind TEXT NOT NULL,
    cause TEXT NOT NULL,
    state_code TEXT NOT NULL,
    program_id TEXT,
    discovered_at TEXT NOT NULL,
    last_damage_at TEXT,
    latitude REAL,
    longitude REAL,
    location_note TEXT,
    herd_id INTEGER REFERENCES herds(id) ON DELETE SET NULL,
    livestock_class TEXT,
    head_dead INTEGER NOT NULL DEFAULT 0,
    head_injured INTEGER NOT NULL DEFAULT 0,
    crop_type TEXT,
    acres_affected REAL,
    description TEXT,
    finding TEXT NOT NULL DEFAULT 'pending',
    closed INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
  )''',
  '''
  CREATE TABLE evidence (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    loss_id INTEGER NOT NULL REFERENCES losses(id) ON DELETE CASCADE,
    seq INTEGER NOT NULL,
    step TEXT NOT NULL,
    file_path TEXT NOT NULL,
    sha256 TEXT NOT NULL,
    size_bytes INTEGER NOT NULL,
    captured_at TEXT NOT NULL,
    latitude REAL,
    longitude REAL,
    accuracy_m REAL,
    altitude_m REAL,
    source TEXT NOT NULL,
    note TEXT,
    prev_hash TEXT NOT NULL,
    entry_hash TEXT NOT NULL,
    retracted_at TEXT,
    retract_reason TEXT,
    UNIQUE (loss_id, seq)
  )''',
  '''
  CREATE TABLE events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    loss_id INTEGER NOT NULL REFERENCES losses(id) ON DELETE CASCADE,
    type TEXT NOT NULL,
    occurred_at TEXT NOT NULL,
    method TEXT,
    party TEXT,
    reference TEXT,
    amount REAL,
    outcome TEXT,
    notes TEXT
  )''',
  'CREATE INDEX events_loss ON events(loss_id, occurred_at)',
  '''
  CREATE TABLE worksheet_lines (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    loss_id INTEGER NOT NULL REFERENCES losses(id) ON DELETE CASCADE,
    kind TEXT NOT NULL,
    description TEXT NOT NULL,
    livestock_class TEXT,
    quantity REAL NOT NULL,
    unit TEXT NOT NULL,
    unit_price REAL NOT NULL,
    factor REAL,
    factor_mode TEXT,
    basis_count INTEGER,
    price_source TEXT,
    price_date TEXT,
    sort_order INTEGER NOT NULL DEFAULT 0
  )''',
  'INSERT INTO ranch_profile (id) VALUES (1)',
];

/// Options for [DatabaseFactory.openDatabase].
OpenDatabaseOptions gamelossDatabaseOptions() => OpenDatabaseOptions(
  version: schemaVersion,
  onConfigure: (db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  },
  onCreate: (db, version) async {
    final batch = db.batch();
    for (final sql in _schemaV1) {
      batch.execute(sql);
    }
    await batch.commit(noResult: true);
  },
  onUpgrade: (db, from, to) async {
    // Future migrations go here, one `if (from < n)` block per version.
  },
);
