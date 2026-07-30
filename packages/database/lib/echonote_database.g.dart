// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'echonote_database.dart';

// ignore_for_file: type=lint
class $ProjectsTable extends Projects with TableInfo<$ProjectsTable, Project> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storagePathMeta = const VerificationMeta(
    'storagePath',
  );
  @override
  late final GeneratedColumn<String> storagePath = GeneratedColumn<String>(
    'storage_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _defaultLanguageMeta = const VerificationMeta(
    'defaultLanguage',
  );
  @override
  late final GeneratedColumn<String> defaultLanguage = GeneratedColumn<String>(
    'default_language',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('de'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    createdAt,
    storagePath,
    defaultLanguage,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<Project> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('storage_path')) {
      context.handle(
        _storagePathMeta,
        storagePath.isAcceptableOrUnknown(
          data['storage_path']!,
          _storagePathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_storagePathMeta);
    }
    if (data.containsKey('default_language')) {
      context.handle(
        _defaultLanguageMeta,
        defaultLanguage.isAcceptableOrUnknown(
          data['default_language']!,
          _defaultLanguageMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Project map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Project(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      storagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storage_path'],
      )!,
      defaultLanguage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_language'],
      )!,
    );
  }

  @override
  $ProjectsTable createAlias(String alias) {
    return $ProjectsTable(attachedDatabase, alias);
  }
}

class Project extends DataClass implements Insertable<Project> {
  final String id;
  final String name;
  final DateTime createdAt;
  final String storagePath;
  final String defaultLanguage;
  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.storagePath,
    required this.defaultLanguage,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['storage_path'] = Variable<String>(storagePath);
    map['default_language'] = Variable<String>(defaultLanguage);
    return map;
  }

  ProjectsCompanion toCompanion(bool nullToAbsent) {
    return ProjectsCompanion(
      id: Value(id),
      name: Value(name),
      createdAt: Value(createdAt),
      storagePath: Value(storagePath),
      defaultLanguage: Value(defaultLanguage),
    );
  }

  factory Project.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Project(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      storagePath: serializer.fromJson<String>(json['storagePath']),
      defaultLanguage: serializer.fromJson<String>(json['defaultLanguage']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'storagePath': serializer.toJson<String>(storagePath),
      'defaultLanguage': serializer.toJson<String>(defaultLanguage),
    };
  }

  Project copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    String? storagePath,
    String? defaultLanguage,
  }) => Project(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    storagePath: storagePath ?? this.storagePath,
    defaultLanguage: defaultLanguage ?? this.defaultLanguage,
  );
  Project copyWithCompanion(ProjectsCompanion data) {
    return Project(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      storagePath: data.storagePath.present
          ? data.storagePath.value
          : this.storagePath,
      defaultLanguage: data.defaultLanguage.present
          ? data.defaultLanguage.value
          : this.defaultLanguage,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Project(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('storagePath: $storagePath, ')
          ..write('defaultLanguage: $defaultLanguage')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, createdAt, storagePath, defaultLanguage);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Project &&
          other.id == this.id &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.storagePath == this.storagePath &&
          other.defaultLanguage == this.defaultLanguage);
}

class ProjectsCompanion extends UpdateCompanion<Project> {
  final Value<String> id;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<String> storagePath;
  final Value<String> defaultLanguage;
  final Value<int> rowid;
  const ProjectsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.storagePath = const Value.absent(),
    this.defaultLanguage = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectsCompanion.insert({
    required String id,
    required String name,
    required DateTime createdAt,
    required String storagePath,
    this.defaultLanguage = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       storagePath = Value(storagePath);
  static Insertable<Project> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<String>? storagePath,
    Expression<String>? defaultLanguage,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (storagePath != null) 'storage_path': storagePath,
      if (defaultLanguage != null) 'default_language': defaultLanguage,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<String>? storagePath,
    Value<String>? defaultLanguage,
    Value<int>? rowid,
  }) {
    return ProjectsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      storagePath: storagePath ?? this.storagePath,
      defaultLanguage: defaultLanguage ?? this.defaultLanguage,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (storagePath.present) {
      map['storage_path'] = Variable<String>(storagePath.value);
    }
    if (defaultLanguage.present) {
      map['default_language'] = Variable<String>(defaultLanguage.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('storagePath: $storagePath, ')
          ..write('defaultLanguage: $defaultLanguage, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordingsTable extends Recordings
    with TableInfo<$RecordingsTable, Recording> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<String> projectId = GeneratedColumn<String>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES projects(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('idle'),
  );
  static const VerificationMeta _sampleRateMeta = const VerificationMeta(
    'sampleRate',
  );
  @override
  late final GeneratedColumn<int> sampleRate = GeneratedColumn<int>(
    'sample_rate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(16000),
  );
  static const VerificationMeta _channelsMeta = const VerificationMeta(
    'channels',
  );
  @override
  late final GeneratedColumn<int> channels = GeneratedColumn<int>(
    'channels',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    title,
    startedAt,
    endedAt,
    durationMs,
    status,
    sampleRate,
    channels,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recordings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Recording> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('sample_rate')) {
      context.handle(
        _sampleRateMeta,
        sampleRate.isAcceptableOrUnknown(data['sample_rate']!, _sampleRateMeta),
      );
    }
    if (data.containsKey('channels')) {
      context.handle(
        _channelsMeta,
        channels.isAcceptableOrUnknown(data['channels']!, _channelsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Recording map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Recording(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      sampleRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_rate'],
      )!,
      channels: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}channels'],
      )!,
    );
  }

  @override
  $RecordingsTable createAlias(String alias) {
    return $RecordingsTable(attachedDatabase, alias);
  }
}

class Recording extends DataClass implements Insertable<Recording> {
  final String id;
  final String projectId;
  final String title;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationMs;
  final String status;
  final int sampleRate;
  final int channels;
  const Recording({
    required this.id,
    required this.projectId,
    required this.title,
    required this.startedAt,
    this.endedAt,
    required this.durationMs,
    required this.status,
    required this.sampleRate,
    required this.channels,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['project_id'] = Variable<String>(projectId);
    map['title'] = Variable<String>(title);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    map['status'] = Variable<String>(status);
    map['sample_rate'] = Variable<int>(sampleRate);
    map['channels'] = Variable<int>(channels);
    return map;
  }

  RecordingsCompanion toCompanion(bool nullToAbsent) {
    return RecordingsCompanion(
      id: Value(id),
      projectId: Value(projectId),
      title: Value(title),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      durationMs: Value(durationMs),
      status: Value(status),
      sampleRate: Value(sampleRate),
      channels: Value(channels),
    );
  }

  factory Recording.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Recording(
      id: serializer.fromJson<String>(json['id']),
      projectId: serializer.fromJson<String>(json['projectId']),
      title: serializer.fromJson<String>(json['title']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      status: serializer.fromJson<String>(json['status']),
      sampleRate: serializer.fromJson<int>(json['sampleRate']),
      channels: serializer.fromJson<int>(json['channels']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'projectId': serializer.toJson<String>(projectId),
      'title': serializer.toJson<String>(title),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'durationMs': serializer.toJson<int>(durationMs),
      'status': serializer.toJson<String>(status),
      'sampleRate': serializer.toJson<int>(sampleRate),
      'channels': serializer.toJson<int>(channels),
    };
  }

  Recording copyWith({
    String? id,
    String? projectId,
    String? title,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    int? durationMs,
    String? status,
    int? sampleRate,
    int? channels,
  }) => Recording(
    id: id ?? this.id,
    projectId: projectId ?? this.projectId,
    title: title ?? this.title,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    durationMs: durationMs ?? this.durationMs,
    status: status ?? this.status,
    sampleRate: sampleRate ?? this.sampleRate,
    channels: channels ?? this.channels,
  );
  Recording copyWithCompanion(RecordingsCompanion data) {
    return Recording(
      id: data.id.present ? data.id.value : this.id,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      title: data.title.present ? data.title.value : this.title,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      status: data.status.present ? data.status.value : this.status,
      sampleRate: data.sampleRate.present
          ? data.sampleRate.value
          : this.sampleRate,
      channels: data.channels.present ? data.channels.value : this.channels,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Recording(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('title: $title, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('status: $status, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('channels: $channels')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    projectId,
    title,
    startedAt,
    endedAt,
    durationMs,
    status,
    sampleRate,
    channels,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Recording &&
          other.id == this.id &&
          other.projectId == this.projectId &&
          other.title == this.title &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.durationMs == this.durationMs &&
          other.status == this.status &&
          other.sampleRate == this.sampleRate &&
          other.channels == this.channels);
}

class RecordingsCompanion extends UpdateCompanion<Recording> {
  final Value<String> id;
  final Value<String> projectId;
  final Value<String> title;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<int> durationMs;
  final Value<String> status;
  final Value<int> sampleRate;
  final Value<int> channels;
  final Value<int> rowid;
  const RecordingsCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.title = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.status = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.channels = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingsCompanion.insert({
    required String id,
    required String projectId,
    required String title,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.status = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.channels = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       projectId = Value(projectId),
       title = Value(title),
       startedAt = Value(startedAt);
  static Insertable<Recording> custom({
    Expression<String>? id,
    Expression<String>? projectId,
    Expression<String>? title,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<int>? durationMs,
    Expression<String>? status,
    Expression<int>? sampleRate,
    Expression<int>? channels,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (title != null) 'title': title,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (status != null) 'status': status,
      if (sampleRate != null) 'sample_rate': sampleRate,
      if (channels != null) 'channels': channels,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingsCompanion copyWith({
    Value<String>? id,
    Value<String>? projectId,
    Value<String>? title,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<int>? durationMs,
    Value<String>? status,
    Value<int>? sampleRate,
    Value<int>? channels,
    Value<int>? rowid,
  }) {
    return RecordingsCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      title: title ?? this.title,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      durationMs: durationMs ?? this.durationMs,
      status: status ?? this.status,
      sampleRate: sampleRate ?? this.sampleRate,
      channels: channels ?? this.channels,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<String>(projectId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (sampleRate.present) {
      map['sample_rate'] = Variable<int>(sampleRate.value);
    }
    if (channels.present) {
      map['channels'] = Variable<int>(channels.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingsCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('title: $title, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('status: $status, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('channels: $channels, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SegmentsTable extends Segments with TableInfo<$SegmentsTable, Segment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SegmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES recordings(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
    'index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta(
    'startMs',
  );
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMsMeta = const VerificationMeta('endMs');
  @override
  late final GeneratedColumn<int> endMs = GeneratedColumn<int>(
    'end_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _byteSizeMeta = const VerificationMeta(
    'byteSize',
  );
  @override
  late final GeneratedColumn<int> byteSize = GeneratedColumn<int>(
    'byte_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finalizedMeta = const VerificationMeta(
    'finalized',
  );
  @override
  late final GeneratedColumn<bool> finalized = GeneratedColumn<bool>(
    'finalized',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("finalized" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _transcriptionStatusMeta =
      const VerificationMeta('transcriptionStatus');
  @override
  late final GeneratedColumn<String> transcriptionStatus =
      GeneratedColumn<String>(
        'transcription_status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('pending'),
      );
  static const VerificationMeta _transcriptionAttemptsMeta =
      const VerificationMeta('transcriptionAttempts');
  @override
  late final GeneratedColumn<int> transcriptionAttempts = GeneratedColumn<int>(
    'transcription_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordingId,
    index,
    filePath,
    startMs,
    endMs,
    byteSize,
    sha256,
    finalized,
    transcriptionStatus,
    transcriptionAttempts,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'segments';
  @override
  VerificationContext validateIntegrity(
    Insertable<Segment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('index')) {
      context.handle(
        _indexMeta,
        index.isAcceptableOrUnknown(data['index']!, _indexMeta),
      );
    } else if (isInserting) {
      context.missing(_indexMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(
        _startMsMeta,
        startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta),
      );
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('end_ms')) {
      context.handle(
        _endMsMeta,
        endMs.isAcceptableOrUnknown(data['end_ms']!, _endMsMeta),
      );
    } else if (isInserting) {
      context.missing(_endMsMeta);
    }
    if (data.containsKey('byte_size')) {
      context.handle(
        _byteSizeMeta,
        byteSize.isAcceptableOrUnknown(data['byte_size']!, _byteSizeMeta),
      );
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    }
    if (data.containsKey('finalized')) {
      context.handle(
        _finalizedMeta,
        finalized.isAcceptableOrUnknown(data['finalized']!, _finalizedMeta),
      );
    }
    if (data.containsKey('transcription_status')) {
      context.handle(
        _transcriptionStatusMeta,
        transcriptionStatus.isAcceptableOrUnknown(
          data['transcription_status']!,
          _transcriptionStatusMeta,
        ),
      );
    }
    if (data.containsKey('transcription_attempts')) {
      context.handle(
        _transcriptionAttemptsMeta,
        transcriptionAttempts.isAcceptableOrUnknown(
          data['transcription_attempts']!,
          _transcriptionAttemptsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Segment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Segment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recording_id'],
      )!,
      index: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}index'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      endMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_ms'],
      )!,
      byteSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_size'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      ),
      finalized: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}finalized'],
      )!,
      transcriptionStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transcription_status'],
      )!,
      transcriptionAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}transcription_attempts'],
      )!,
    );
  }

  @override
  $SegmentsTable createAlias(String alias) {
    return $SegmentsTable(attachedDatabase, alias);
  }
}

class Segment extends DataClass implements Insertable<Segment> {
  final String id;
  final String recordingId;
  final int index;
  final String filePath;
  final int startMs;
  final int endMs;
  final int byteSize;
  final String? sha256;
  final bool finalized;
  final String transcriptionStatus;
  final int transcriptionAttempts;
  const Segment({
    required this.id,
    required this.recordingId,
    required this.index,
    required this.filePath,
    required this.startMs,
    required this.endMs,
    required this.byteSize,
    this.sha256,
    required this.finalized,
    required this.transcriptionStatus,
    required this.transcriptionAttempts,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['recording_id'] = Variable<String>(recordingId);
    map['index'] = Variable<int>(index);
    map['file_path'] = Variable<String>(filePath);
    map['start_ms'] = Variable<int>(startMs);
    map['end_ms'] = Variable<int>(endMs);
    map['byte_size'] = Variable<int>(byteSize);
    if (!nullToAbsent || sha256 != null) {
      map['sha256'] = Variable<String>(sha256);
    }
    map['finalized'] = Variable<bool>(finalized);
    map['transcription_status'] = Variable<String>(transcriptionStatus);
    map['transcription_attempts'] = Variable<int>(transcriptionAttempts);
    return map;
  }

  SegmentsCompanion toCompanion(bool nullToAbsent) {
    return SegmentsCompanion(
      id: Value(id),
      recordingId: Value(recordingId),
      index: Value(index),
      filePath: Value(filePath),
      startMs: Value(startMs),
      endMs: Value(endMs),
      byteSize: Value(byteSize),
      sha256: sha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(sha256),
      finalized: Value(finalized),
      transcriptionStatus: Value(transcriptionStatus),
      transcriptionAttempts: Value(transcriptionAttempts),
    );
  }

  factory Segment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Segment(
      id: serializer.fromJson<String>(json['id']),
      recordingId: serializer.fromJson<String>(json['recordingId']),
      index: serializer.fromJson<int>(json['index']),
      filePath: serializer.fromJson<String>(json['filePath']),
      startMs: serializer.fromJson<int>(json['startMs']),
      endMs: serializer.fromJson<int>(json['endMs']),
      byteSize: serializer.fromJson<int>(json['byteSize']),
      sha256: serializer.fromJson<String?>(json['sha256']),
      finalized: serializer.fromJson<bool>(json['finalized']),
      transcriptionStatus: serializer.fromJson<String>(
        json['transcriptionStatus'],
      ),
      transcriptionAttempts: serializer.fromJson<int>(
        json['transcriptionAttempts'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'recordingId': serializer.toJson<String>(recordingId),
      'index': serializer.toJson<int>(index),
      'filePath': serializer.toJson<String>(filePath),
      'startMs': serializer.toJson<int>(startMs),
      'endMs': serializer.toJson<int>(endMs),
      'byteSize': serializer.toJson<int>(byteSize),
      'sha256': serializer.toJson<String?>(sha256),
      'finalized': serializer.toJson<bool>(finalized),
      'transcriptionStatus': serializer.toJson<String>(transcriptionStatus),
      'transcriptionAttempts': serializer.toJson<int>(transcriptionAttempts),
    };
  }

  Segment copyWith({
    String? id,
    String? recordingId,
    int? index,
    String? filePath,
    int? startMs,
    int? endMs,
    int? byteSize,
    Value<String?> sha256 = const Value.absent(),
    bool? finalized,
    String? transcriptionStatus,
    int? transcriptionAttempts,
  }) => Segment(
    id: id ?? this.id,
    recordingId: recordingId ?? this.recordingId,
    index: index ?? this.index,
    filePath: filePath ?? this.filePath,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    byteSize: byteSize ?? this.byteSize,
    sha256: sha256.present ? sha256.value : this.sha256,
    finalized: finalized ?? this.finalized,
    transcriptionStatus: transcriptionStatus ?? this.transcriptionStatus,
    transcriptionAttempts: transcriptionAttempts ?? this.transcriptionAttempts,
  );
  Segment copyWithCompanion(SegmentsCompanion data) {
    return Segment(
      id: data.id.present ? data.id.value : this.id,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      index: data.index.present ? data.index.value : this.index,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      endMs: data.endMs.present ? data.endMs.value : this.endMs,
      byteSize: data.byteSize.present ? data.byteSize.value : this.byteSize,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      finalized: data.finalized.present ? data.finalized.value : this.finalized,
      transcriptionStatus: data.transcriptionStatus.present
          ? data.transcriptionStatus.value
          : this.transcriptionStatus,
      transcriptionAttempts: data.transcriptionAttempts.present
          ? data.transcriptionAttempts.value
          : this.transcriptionAttempts,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Segment(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('index: $index, ')
          ..write('filePath: $filePath, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('byteSize: $byteSize, ')
          ..write('sha256: $sha256, ')
          ..write('finalized: $finalized, ')
          ..write('transcriptionStatus: $transcriptionStatus, ')
          ..write('transcriptionAttempts: $transcriptionAttempts')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    recordingId,
    index,
    filePath,
    startMs,
    endMs,
    byteSize,
    sha256,
    finalized,
    transcriptionStatus,
    transcriptionAttempts,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Segment &&
          other.id == this.id &&
          other.recordingId == this.recordingId &&
          other.index == this.index &&
          other.filePath == this.filePath &&
          other.startMs == this.startMs &&
          other.endMs == this.endMs &&
          other.byteSize == this.byteSize &&
          other.sha256 == this.sha256 &&
          other.finalized == this.finalized &&
          other.transcriptionStatus == this.transcriptionStatus &&
          other.transcriptionAttempts == this.transcriptionAttempts);
}

class SegmentsCompanion extends UpdateCompanion<Segment> {
  final Value<String> id;
  final Value<String> recordingId;
  final Value<int> index;
  final Value<String> filePath;
  final Value<int> startMs;
  final Value<int> endMs;
  final Value<int> byteSize;
  final Value<String?> sha256;
  final Value<bool> finalized;
  final Value<String> transcriptionStatus;
  final Value<int> transcriptionAttempts;
  final Value<int> rowid;
  const SegmentsCompanion({
    this.id = const Value.absent(),
    this.recordingId = const Value.absent(),
    this.index = const Value.absent(),
    this.filePath = const Value.absent(),
    this.startMs = const Value.absent(),
    this.endMs = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.finalized = const Value.absent(),
    this.transcriptionStatus = const Value.absent(),
    this.transcriptionAttempts = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SegmentsCompanion.insert({
    required String id,
    required String recordingId,
    required int index,
    required String filePath,
    required int startMs,
    required int endMs,
    this.byteSize = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.finalized = const Value.absent(),
    this.transcriptionStatus = const Value.absent(),
    this.transcriptionAttempts = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       recordingId = Value(recordingId),
       index = Value(index),
       filePath = Value(filePath),
       startMs = Value(startMs),
       endMs = Value(endMs);
  static Insertable<Segment> custom({
    Expression<String>? id,
    Expression<String>? recordingId,
    Expression<int>? index,
    Expression<String>? filePath,
    Expression<int>? startMs,
    Expression<int>? endMs,
    Expression<int>? byteSize,
    Expression<String>? sha256,
    Expression<bool>? finalized,
    Expression<String>? transcriptionStatus,
    Expression<int>? transcriptionAttempts,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordingId != null) 'recording_id': recordingId,
      if (index != null) 'index': index,
      if (filePath != null) 'file_path': filePath,
      if (startMs != null) 'start_ms': startMs,
      if (endMs != null) 'end_ms': endMs,
      if (byteSize != null) 'byte_size': byteSize,
      if (sha256 != null) 'sha256': sha256,
      if (finalized != null) 'finalized': finalized,
      if (transcriptionStatus != null)
        'transcription_status': transcriptionStatus,
      if (transcriptionAttempts != null)
        'transcription_attempts': transcriptionAttempts,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SegmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? recordingId,
    Value<int>? index,
    Value<String>? filePath,
    Value<int>? startMs,
    Value<int>? endMs,
    Value<int>? byteSize,
    Value<String?>? sha256,
    Value<bool>? finalized,
    Value<String>? transcriptionStatus,
    Value<int>? transcriptionAttempts,
    Value<int>? rowid,
  }) {
    return SegmentsCompanion(
      id: id ?? this.id,
      recordingId: recordingId ?? this.recordingId,
      index: index ?? this.index,
      filePath: filePath ?? this.filePath,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      byteSize: byteSize ?? this.byteSize,
      sha256: sha256 ?? this.sha256,
      finalized: finalized ?? this.finalized,
      transcriptionStatus: transcriptionStatus ?? this.transcriptionStatus,
      transcriptionAttempts:
          transcriptionAttempts ?? this.transcriptionAttempts,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (endMs.present) {
      map['end_ms'] = Variable<int>(endMs.value);
    }
    if (byteSize.present) {
      map['byte_size'] = Variable<int>(byteSize.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (finalized.present) {
      map['finalized'] = Variable<bool>(finalized.value);
    }
    if (transcriptionStatus.present) {
      map['transcription_status'] = Variable<String>(transcriptionStatus.value);
    }
    if (transcriptionAttempts.present) {
      map['transcription_attempts'] = Variable<int>(
        transcriptionAttempts.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SegmentsCompanion(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('index: $index, ')
          ..write('filePath: $filePath, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('byteSize: $byteSize, ')
          ..write('sha256: $sha256, ')
          ..write('finalized: $finalized, ')
          ..write('transcriptionStatus: $transcriptionStatus, ')
          ..write('transcriptionAttempts: $transcriptionAttempts, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SentencesTable extends Sentences
    with TableInfo<$SentencesTable, Sentence> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SentencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES recordings(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _segmentIdMeta = const VerificationMeta(
    'segmentId',
  );
  @override
  late final GeneratedColumn<String> segmentId = GeneratedColumn<String>(
    'segment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES segments(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta(
    'startMs',
  );
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMsMeta = const VerificationMeta('endMs');
  @override
  late final GeneratedColumn<int> endMs = GeneratedColumn<int>(
    'end_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _audioSegmentIdMeta = const VerificationMeta(
    'audioSegmentId',
  );
  @override
  late final GeneratedColumn<String> audioSegmentId = GeneratedColumn<String>(
    'audio_segment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _audioOffsetMsMeta = const VerificationMeta(
    'audioOffsetMs',
  );
  @override
  late final GeneratedColumn<int> audioOffsetMs = GeneratedColumn<int>(
    'audio_offset_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isUncertainMeta = const VerificationMeta(
    'isUncertain',
  );
  @override
  late final GeneratedColumn<bool> isUncertain = GeneratedColumn<bool>(
    'is_uncertain',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_uncertain" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _editedByUserMeta = const VerificationMeta(
    'editedByUser',
  );
  @override
  late final GeneratedColumn<bool> editedByUser = GeneratedColumn<bool>(
    'edited_by_user',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("edited_by_user" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordingId,
    segmentId,
    content,
    startMs,
    endMs,
    confidence,
    audioSegmentId,
    audioOffsetMs,
    isUncertain,
    model,
    editedByUser,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sentences';
  @override
  VerificationContext validateIntegrity(
    Insertable<Sentence> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('segment_id')) {
      context.handle(
        _segmentIdMeta,
        segmentId.isAcceptableOrUnknown(data['segment_id']!, _segmentIdMeta),
      );
    } else if (isInserting) {
      context.missing(_segmentIdMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(
        _startMsMeta,
        startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta),
      );
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('end_ms')) {
      context.handle(
        _endMsMeta,
        endMs.isAcceptableOrUnknown(data['end_ms']!, _endMsMeta),
      );
    } else if (isInserting) {
      context.missing(_endMsMeta);
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    } else if (isInserting) {
      context.missing(_confidenceMeta);
    }
    if (data.containsKey('audio_segment_id')) {
      context.handle(
        _audioSegmentIdMeta,
        audioSegmentId.isAcceptableOrUnknown(
          data['audio_segment_id']!,
          _audioSegmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_audioSegmentIdMeta);
    }
    if (data.containsKey('audio_offset_ms')) {
      context.handle(
        _audioOffsetMsMeta,
        audioOffsetMs.isAcceptableOrUnknown(
          data['audio_offset_ms']!,
          _audioOffsetMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_audioOffsetMsMeta);
    }
    if (data.containsKey('is_uncertain')) {
      context.handle(
        _isUncertainMeta,
        isUncertain.isAcceptableOrUnknown(
          data['is_uncertain']!,
          _isUncertainMeta,
        ),
      );
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    }
    if (data.containsKey('edited_by_user')) {
      context.handle(
        _editedByUserMeta,
        editedByUser.isAcceptableOrUnknown(
          data['edited_by_user']!,
          _editedByUserMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Sentence map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Sentence(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recording_id'],
      )!,
      segmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}segment_id'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      endMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_ms'],
      )!,
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      audioSegmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}audio_segment_id'],
      )!,
      audioOffsetMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}audio_offset_ms'],
      )!,
      isUncertain: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_uncertain'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      editedByUser: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}edited_by_user'],
      )!,
    );
  }

  @override
  $SentencesTable createAlias(String alias) {
    return $SentencesTable(attachedDatabase, alias);
  }
}

class Sentence extends DataClass implements Insertable<Sentence> {
  final String id;
  final String recordingId;
  final String segmentId;
  final String content;
  final int startMs;
  final int endMs;
  final double confidence;
  final String audioSegmentId;
  final int audioOffsetMs;
  final bool isUncertain;
  final String model;
  final bool editedByUser;
  const Sentence({
    required this.id,
    required this.recordingId,
    required this.segmentId,
    required this.content,
    required this.startMs,
    required this.endMs,
    required this.confidence,
    required this.audioSegmentId,
    required this.audioOffsetMs,
    required this.isUncertain,
    required this.model,
    required this.editedByUser,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['recording_id'] = Variable<String>(recordingId);
    map['segment_id'] = Variable<String>(segmentId);
    map['content'] = Variable<String>(content);
    map['start_ms'] = Variable<int>(startMs);
    map['end_ms'] = Variable<int>(endMs);
    map['confidence'] = Variable<double>(confidence);
    map['audio_segment_id'] = Variable<String>(audioSegmentId);
    map['audio_offset_ms'] = Variable<int>(audioOffsetMs);
    map['is_uncertain'] = Variable<bool>(isUncertain);
    map['model'] = Variable<String>(model);
    map['edited_by_user'] = Variable<bool>(editedByUser);
    return map;
  }

  SentencesCompanion toCompanion(bool nullToAbsent) {
    return SentencesCompanion(
      id: Value(id),
      recordingId: Value(recordingId),
      segmentId: Value(segmentId),
      content: Value(content),
      startMs: Value(startMs),
      endMs: Value(endMs),
      confidence: Value(confidence),
      audioSegmentId: Value(audioSegmentId),
      audioOffsetMs: Value(audioOffsetMs),
      isUncertain: Value(isUncertain),
      model: Value(model),
      editedByUser: Value(editedByUser),
    );
  }

  factory Sentence.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Sentence(
      id: serializer.fromJson<String>(json['id']),
      recordingId: serializer.fromJson<String>(json['recordingId']),
      segmentId: serializer.fromJson<String>(json['segmentId']),
      content: serializer.fromJson<String>(json['content']),
      startMs: serializer.fromJson<int>(json['startMs']),
      endMs: serializer.fromJson<int>(json['endMs']),
      confidence: serializer.fromJson<double>(json['confidence']),
      audioSegmentId: serializer.fromJson<String>(json['audioSegmentId']),
      audioOffsetMs: serializer.fromJson<int>(json['audioOffsetMs']),
      isUncertain: serializer.fromJson<bool>(json['isUncertain']),
      model: serializer.fromJson<String>(json['model']),
      editedByUser: serializer.fromJson<bool>(json['editedByUser']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'recordingId': serializer.toJson<String>(recordingId),
      'segmentId': serializer.toJson<String>(segmentId),
      'content': serializer.toJson<String>(content),
      'startMs': serializer.toJson<int>(startMs),
      'endMs': serializer.toJson<int>(endMs),
      'confidence': serializer.toJson<double>(confidence),
      'audioSegmentId': serializer.toJson<String>(audioSegmentId),
      'audioOffsetMs': serializer.toJson<int>(audioOffsetMs),
      'isUncertain': serializer.toJson<bool>(isUncertain),
      'model': serializer.toJson<String>(model),
      'editedByUser': serializer.toJson<bool>(editedByUser),
    };
  }

  Sentence copyWith({
    String? id,
    String? recordingId,
    String? segmentId,
    String? content,
    int? startMs,
    int? endMs,
    double? confidence,
    String? audioSegmentId,
    int? audioOffsetMs,
    bool? isUncertain,
    String? model,
    bool? editedByUser,
  }) => Sentence(
    id: id ?? this.id,
    recordingId: recordingId ?? this.recordingId,
    segmentId: segmentId ?? this.segmentId,
    content: content ?? this.content,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    confidence: confidence ?? this.confidence,
    audioSegmentId: audioSegmentId ?? this.audioSegmentId,
    audioOffsetMs: audioOffsetMs ?? this.audioOffsetMs,
    isUncertain: isUncertain ?? this.isUncertain,
    model: model ?? this.model,
    editedByUser: editedByUser ?? this.editedByUser,
  );
  Sentence copyWithCompanion(SentencesCompanion data) {
    return Sentence(
      id: data.id.present ? data.id.value : this.id,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      segmentId: data.segmentId.present ? data.segmentId.value : this.segmentId,
      content: data.content.present ? data.content.value : this.content,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      endMs: data.endMs.present ? data.endMs.value : this.endMs,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      audioSegmentId: data.audioSegmentId.present
          ? data.audioSegmentId.value
          : this.audioSegmentId,
      audioOffsetMs: data.audioOffsetMs.present
          ? data.audioOffsetMs.value
          : this.audioOffsetMs,
      isUncertain: data.isUncertain.present
          ? data.isUncertain.value
          : this.isUncertain,
      model: data.model.present ? data.model.value : this.model,
      editedByUser: data.editedByUser.present
          ? data.editedByUser.value
          : this.editedByUser,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Sentence(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('segmentId: $segmentId, ')
          ..write('content: $content, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('confidence: $confidence, ')
          ..write('audioSegmentId: $audioSegmentId, ')
          ..write('audioOffsetMs: $audioOffsetMs, ')
          ..write('isUncertain: $isUncertain, ')
          ..write('model: $model, ')
          ..write('editedByUser: $editedByUser')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    recordingId,
    segmentId,
    content,
    startMs,
    endMs,
    confidence,
    audioSegmentId,
    audioOffsetMs,
    isUncertain,
    model,
    editedByUser,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Sentence &&
          other.id == this.id &&
          other.recordingId == this.recordingId &&
          other.segmentId == this.segmentId &&
          other.content == this.content &&
          other.startMs == this.startMs &&
          other.endMs == this.endMs &&
          other.confidence == this.confidence &&
          other.audioSegmentId == this.audioSegmentId &&
          other.audioOffsetMs == this.audioOffsetMs &&
          other.isUncertain == this.isUncertain &&
          other.model == this.model &&
          other.editedByUser == this.editedByUser);
}

class SentencesCompanion extends UpdateCompanion<Sentence> {
  final Value<String> id;
  final Value<String> recordingId;
  final Value<String> segmentId;
  final Value<String> content;
  final Value<int> startMs;
  final Value<int> endMs;
  final Value<double> confidence;
  final Value<String> audioSegmentId;
  final Value<int> audioOffsetMs;
  final Value<bool> isUncertain;
  final Value<String> model;
  final Value<bool> editedByUser;
  final Value<int> rowid;
  const SentencesCompanion({
    this.id = const Value.absent(),
    this.recordingId = const Value.absent(),
    this.segmentId = const Value.absent(),
    this.content = const Value.absent(),
    this.startMs = const Value.absent(),
    this.endMs = const Value.absent(),
    this.confidence = const Value.absent(),
    this.audioSegmentId = const Value.absent(),
    this.audioOffsetMs = const Value.absent(),
    this.isUncertain = const Value.absent(),
    this.model = const Value.absent(),
    this.editedByUser = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SentencesCompanion.insert({
    required String id,
    required String recordingId,
    required String segmentId,
    required String content,
    required int startMs,
    required int endMs,
    required double confidence,
    required String audioSegmentId,
    required int audioOffsetMs,
    this.isUncertain = const Value.absent(),
    this.model = const Value.absent(),
    this.editedByUser = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       recordingId = Value(recordingId),
       segmentId = Value(segmentId),
       content = Value(content),
       startMs = Value(startMs),
       endMs = Value(endMs),
       confidence = Value(confidence),
       audioSegmentId = Value(audioSegmentId),
       audioOffsetMs = Value(audioOffsetMs);
  static Insertable<Sentence> custom({
    Expression<String>? id,
    Expression<String>? recordingId,
    Expression<String>? segmentId,
    Expression<String>? content,
    Expression<int>? startMs,
    Expression<int>? endMs,
    Expression<double>? confidence,
    Expression<String>? audioSegmentId,
    Expression<int>? audioOffsetMs,
    Expression<bool>? isUncertain,
    Expression<String>? model,
    Expression<bool>? editedByUser,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordingId != null) 'recording_id': recordingId,
      if (segmentId != null) 'segment_id': segmentId,
      if (content != null) 'content': content,
      if (startMs != null) 'start_ms': startMs,
      if (endMs != null) 'end_ms': endMs,
      if (confidence != null) 'confidence': confidence,
      if (audioSegmentId != null) 'audio_segment_id': audioSegmentId,
      if (audioOffsetMs != null) 'audio_offset_ms': audioOffsetMs,
      if (isUncertain != null) 'is_uncertain': isUncertain,
      if (model != null) 'model': model,
      if (editedByUser != null) 'edited_by_user': editedByUser,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SentencesCompanion copyWith({
    Value<String>? id,
    Value<String>? recordingId,
    Value<String>? segmentId,
    Value<String>? content,
    Value<int>? startMs,
    Value<int>? endMs,
    Value<double>? confidence,
    Value<String>? audioSegmentId,
    Value<int>? audioOffsetMs,
    Value<bool>? isUncertain,
    Value<String>? model,
    Value<bool>? editedByUser,
    Value<int>? rowid,
  }) {
    return SentencesCompanion(
      id: id ?? this.id,
      recordingId: recordingId ?? this.recordingId,
      segmentId: segmentId ?? this.segmentId,
      content: content ?? this.content,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      confidence: confidence ?? this.confidence,
      audioSegmentId: audioSegmentId ?? this.audioSegmentId,
      audioOffsetMs: audioOffsetMs ?? this.audioOffsetMs,
      isUncertain: isUncertain ?? this.isUncertain,
      model: model ?? this.model,
      editedByUser: editedByUser ?? this.editedByUser,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
    }
    if (segmentId.present) {
      map['segment_id'] = Variable<String>(segmentId.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (endMs.present) {
      map['end_ms'] = Variable<int>(endMs.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (audioSegmentId.present) {
      map['audio_segment_id'] = Variable<String>(audioSegmentId.value);
    }
    if (audioOffsetMs.present) {
      map['audio_offset_ms'] = Variable<int>(audioOffsetMs.value);
    }
    if (isUncertain.present) {
      map['is_uncertain'] = Variable<bool>(isUncertain.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (editedByUser.present) {
      map['edited_by_user'] = Variable<bool>(editedByUser.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SentencesCompanion(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('segmentId: $segmentId, ')
          ..write('content: $content, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('confidence: $confidence, ')
          ..write('audioSegmentId: $audioSegmentId, ')
          ..write('audioOffsetMs: $audioOffsetMs, ')
          ..write('isUncertain: $isUncertain, ')
          ..write('model: $model, ')
          ..write('editedByUser: $editedByUser, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SummariesTable extends Summaries
    with TableInfo<$SummariesTable, Summary> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SummariesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordingIdMeta = const VerificationMeta(
    'recordingId',
  );
  @override
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES recordings(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<String> level = GeneratedColumn<String>(
    'level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('standard'),
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _basedOnTranscriptHashMeta =
      const VerificationMeta('basedOnTranscriptHash');
  @override
  late final GeneratedColumn<String> basedOnTranscriptHash =
      GeneratedColumn<String>(
        'based_on_transcript_hash',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(''),
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordingId,
    content,
    createdAt,
    level,
    model,
    basedOnTranscriptHash,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'summaries';
  @override
  VerificationContext validateIntegrity(
    Insertable<Summary> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(
          data['recording_id']!,
          _recordingIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    }
    if (data.containsKey('based_on_transcript_hash')) {
      context.handle(
        _basedOnTranscriptHashMeta,
        basedOnTranscriptHash.isAcceptableOrUnknown(
          data['based_on_transcript_hash']!,
          _basedOnTranscriptHashMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Summary map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Summary(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recording_id'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}level'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      basedOnTranscriptHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}based_on_transcript_hash'],
      )!,
    );
  }

  @override
  $SummariesTable createAlias(String alias) {
    return $SummariesTable(attachedDatabase, alias);
  }
}

class Summary extends DataClass implements Insertable<Summary> {
  final String id;
  final String recordingId;
  final String content;
  final DateTime createdAt;
  final String level;
  final String model;
  final String basedOnTranscriptHash;
  const Summary({
    required this.id,
    required this.recordingId,
    required this.content,
    required this.createdAt,
    required this.level,
    required this.model,
    required this.basedOnTranscriptHash,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['recording_id'] = Variable<String>(recordingId);
    map['content'] = Variable<String>(content);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['level'] = Variable<String>(level);
    map['model'] = Variable<String>(model);
    map['based_on_transcript_hash'] = Variable<String>(basedOnTranscriptHash);
    return map;
  }

  SummariesCompanion toCompanion(bool nullToAbsent) {
    return SummariesCompanion(
      id: Value(id),
      recordingId: Value(recordingId),
      content: Value(content),
      createdAt: Value(createdAt),
      level: Value(level),
      model: Value(model),
      basedOnTranscriptHash: Value(basedOnTranscriptHash),
    );
  }

  factory Summary.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Summary(
      id: serializer.fromJson<String>(json['id']),
      recordingId: serializer.fromJson<String>(json['recordingId']),
      content: serializer.fromJson<String>(json['content']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      level: serializer.fromJson<String>(json['level']),
      model: serializer.fromJson<String>(json['model']),
      basedOnTranscriptHash: serializer.fromJson<String>(
        json['basedOnTranscriptHash'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'recordingId': serializer.toJson<String>(recordingId),
      'content': serializer.toJson<String>(content),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'level': serializer.toJson<String>(level),
      'model': serializer.toJson<String>(model),
      'basedOnTranscriptHash': serializer.toJson<String>(basedOnTranscriptHash),
    };
  }

  Summary copyWith({
    String? id,
    String? recordingId,
    String? content,
    DateTime? createdAt,
    String? level,
    String? model,
    String? basedOnTranscriptHash,
  }) => Summary(
    id: id ?? this.id,
    recordingId: recordingId ?? this.recordingId,
    content: content ?? this.content,
    createdAt: createdAt ?? this.createdAt,
    level: level ?? this.level,
    model: model ?? this.model,
    basedOnTranscriptHash: basedOnTranscriptHash ?? this.basedOnTranscriptHash,
  );
  Summary copyWithCompanion(SummariesCompanion data) {
    return Summary(
      id: data.id.present ? data.id.value : this.id,
      recordingId: data.recordingId.present
          ? data.recordingId.value
          : this.recordingId,
      content: data.content.present ? data.content.value : this.content,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      level: data.level.present ? data.level.value : this.level,
      model: data.model.present ? data.model.value : this.model,
      basedOnTranscriptHash: data.basedOnTranscriptHash.present
          ? data.basedOnTranscriptHash.value
          : this.basedOnTranscriptHash,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Summary(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('content: $content, ')
          ..write('createdAt: $createdAt, ')
          ..write('level: $level, ')
          ..write('model: $model, ')
          ..write('basedOnTranscriptHash: $basedOnTranscriptHash')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    recordingId,
    content,
    createdAt,
    level,
    model,
    basedOnTranscriptHash,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Summary &&
          other.id == this.id &&
          other.recordingId == this.recordingId &&
          other.content == this.content &&
          other.createdAt == this.createdAt &&
          other.level == this.level &&
          other.model == this.model &&
          other.basedOnTranscriptHash == this.basedOnTranscriptHash);
}

class SummariesCompanion extends UpdateCompanion<Summary> {
  final Value<String> id;
  final Value<String> recordingId;
  final Value<String> content;
  final Value<DateTime> createdAt;
  final Value<String> level;
  final Value<String> model;
  final Value<String> basedOnTranscriptHash;
  final Value<int> rowid;
  const SummariesCompanion({
    this.id = const Value.absent(),
    this.recordingId = const Value.absent(),
    this.content = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.level = const Value.absent(),
    this.model = const Value.absent(),
    this.basedOnTranscriptHash = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SummariesCompanion.insert({
    required String id,
    required String recordingId,
    required String content,
    required DateTime createdAt,
    this.level = const Value.absent(),
    this.model = const Value.absent(),
    this.basedOnTranscriptHash = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       recordingId = Value(recordingId),
       content = Value(content),
       createdAt = Value(createdAt);
  static Insertable<Summary> custom({
    Expression<String>? id,
    Expression<String>? recordingId,
    Expression<String>? content,
    Expression<DateTime>? createdAt,
    Expression<String>? level,
    Expression<String>? model,
    Expression<String>? basedOnTranscriptHash,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordingId != null) 'recording_id': recordingId,
      if (content != null) 'content': content,
      if (createdAt != null) 'created_at': createdAt,
      if (level != null) 'level': level,
      if (model != null) 'model': model,
      if (basedOnTranscriptHash != null)
        'based_on_transcript_hash': basedOnTranscriptHash,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SummariesCompanion copyWith({
    Value<String>? id,
    Value<String>? recordingId,
    Value<String>? content,
    Value<DateTime>? createdAt,
    Value<String>? level,
    Value<String>? model,
    Value<String>? basedOnTranscriptHash,
    Value<int>? rowid,
  }) {
    return SummariesCompanion(
      id: id ?? this.id,
      recordingId: recordingId ?? this.recordingId,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      level: level ?? this.level,
      model: model ?? this.model,
      basedOnTranscriptHash:
          basedOnTranscriptHash ?? this.basedOnTranscriptHash,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (level.present) {
      map['level'] = Variable<String>(level.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (basedOnTranscriptHash.present) {
      map['based_on_transcript_hash'] = Variable<String>(
        basedOnTranscriptHash.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SummariesCompanion(')
          ..write('id: $id, ')
          ..write('recordingId: $recordingId, ')
          ..write('content: $content, ')
          ..write('createdAt: $createdAt, ')
          ..write('level: $level, ')
          ..write('model: $model, ')
          ..write('basedOnTranscriptHash: $basedOnTranscriptHash, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SummaryClaimsTable extends SummaryClaims
    with TableInfo<$SummaryClaimsTable, SummaryClaim> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SummaryClaimsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryIdMeta = const VerificationMeta(
    'summaryId',
  );
  @override
  late final GeneratedColumn<String> summaryId = GeneratedColumn<String>(
    'summary_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES summaries(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isUncertainMeta = const VerificationMeta(
    'isUncertain',
  );
  @override
  late final GeneratedColumn<bool> isUncertain = GeneratedColumn<bool>(
    'is_uncertain',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_uncertain" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    summaryId,
    position,
    content,
    isUncertain,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'summary_claims';
  @override
  VerificationContext validateIntegrity(
    Insertable<SummaryClaim> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('summary_id')) {
      context.handle(
        _summaryIdMeta,
        summaryId.isAcceptableOrUnknown(data['summary_id']!, _summaryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_summaryIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('is_uncertain')) {
      context.handle(
        _isUncertainMeta,
        isUncertain.isAcceptableOrUnknown(
          data['is_uncertain']!,
          _isUncertainMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SummaryClaim map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SummaryClaim(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      summaryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      isUncertain: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_uncertain'],
      )!,
    );
  }

  @override
  $SummaryClaimsTable createAlias(String alias) {
    return $SummaryClaimsTable(attachedDatabase, alias);
  }
}

class SummaryClaim extends DataClass implements Insertable<SummaryClaim> {
  final String id;
  final String summaryId;
  final int position;
  final String content;
  final bool isUncertain;
  const SummaryClaim({
    required this.id,
    required this.summaryId,
    required this.position,
    required this.content,
    required this.isUncertain,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['summary_id'] = Variable<String>(summaryId);
    map['position'] = Variable<int>(position);
    map['content'] = Variable<String>(content);
    map['is_uncertain'] = Variable<bool>(isUncertain);
    return map;
  }

  SummaryClaimsCompanion toCompanion(bool nullToAbsent) {
    return SummaryClaimsCompanion(
      id: Value(id),
      summaryId: Value(summaryId),
      position: Value(position),
      content: Value(content),
      isUncertain: Value(isUncertain),
    );
  }

  factory SummaryClaim.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SummaryClaim(
      id: serializer.fromJson<String>(json['id']),
      summaryId: serializer.fromJson<String>(json['summaryId']),
      position: serializer.fromJson<int>(json['position']),
      content: serializer.fromJson<String>(json['content']),
      isUncertain: serializer.fromJson<bool>(json['isUncertain']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'summaryId': serializer.toJson<String>(summaryId),
      'position': serializer.toJson<int>(position),
      'content': serializer.toJson<String>(content),
      'isUncertain': serializer.toJson<bool>(isUncertain),
    };
  }

  SummaryClaim copyWith({
    String? id,
    String? summaryId,
    int? position,
    String? content,
    bool? isUncertain,
  }) => SummaryClaim(
    id: id ?? this.id,
    summaryId: summaryId ?? this.summaryId,
    position: position ?? this.position,
    content: content ?? this.content,
    isUncertain: isUncertain ?? this.isUncertain,
  );
  SummaryClaim copyWithCompanion(SummaryClaimsCompanion data) {
    return SummaryClaim(
      id: data.id.present ? data.id.value : this.id,
      summaryId: data.summaryId.present ? data.summaryId.value : this.summaryId,
      position: data.position.present ? data.position.value : this.position,
      content: data.content.present ? data.content.value : this.content,
      isUncertain: data.isUncertain.present
          ? data.isUncertain.value
          : this.isUncertain,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SummaryClaim(')
          ..write('id: $id, ')
          ..write('summaryId: $summaryId, ')
          ..write('position: $position, ')
          ..write('content: $content, ')
          ..write('isUncertain: $isUncertain')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, summaryId, position, content, isUncertain);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SummaryClaim &&
          other.id == this.id &&
          other.summaryId == this.summaryId &&
          other.position == this.position &&
          other.content == this.content &&
          other.isUncertain == this.isUncertain);
}

class SummaryClaimsCompanion extends UpdateCompanion<SummaryClaim> {
  final Value<String> id;
  final Value<String> summaryId;
  final Value<int> position;
  final Value<String> content;
  final Value<bool> isUncertain;
  final Value<int> rowid;
  const SummaryClaimsCompanion({
    this.id = const Value.absent(),
    this.summaryId = const Value.absent(),
    this.position = const Value.absent(),
    this.content = const Value.absent(),
    this.isUncertain = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SummaryClaimsCompanion.insert({
    required String id,
    required String summaryId,
    required int position,
    required String content,
    this.isUncertain = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       summaryId = Value(summaryId),
       position = Value(position),
       content = Value(content);
  static Insertable<SummaryClaim> custom({
    Expression<String>? id,
    Expression<String>? summaryId,
    Expression<int>? position,
    Expression<String>? content,
    Expression<bool>? isUncertain,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (summaryId != null) 'summary_id': summaryId,
      if (position != null) 'position': position,
      if (content != null) 'content': content,
      if (isUncertain != null) 'is_uncertain': isUncertain,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SummaryClaimsCompanion copyWith({
    Value<String>? id,
    Value<String>? summaryId,
    Value<int>? position,
    Value<String>? content,
    Value<bool>? isUncertain,
    Value<int>? rowid,
  }) {
    return SummaryClaimsCompanion(
      id: id ?? this.id,
      summaryId: summaryId ?? this.summaryId,
      position: position ?? this.position,
      content: content ?? this.content,
      isUncertain: isUncertain ?? this.isUncertain,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (summaryId.present) {
      map['summary_id'] = Variable<String>(summaryId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (isUncertain.present) {
      map['is_uncertain'] = Variable<bool>(isUncertain.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SummaryClaimsCompanion(')
          ..write('id: $id, ')
          ..write('summaryId: $summaryId, ')
          ..write('position: $position, ')
          ..write('content: $content, ')
          ..write('isUncertain: $isUncertain, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SummaryClaimSourcesTable extends SummaryClaimSources
    with TableInfo<$SummaryClaimSourcesTable, SummaryClaimSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SummaryClaimSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _claimIdMeta = const VerificationMeta(
    'claimId',
  );
  @override
  late final GeneratedColumn<String> claimId = GeneratedColumn<String>(
    'claim_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL REFERENCES summary_claims(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _sentenceIdMeta = const VerificationMeta(
    'sentenceId',
  );
  @override
  late final GeneratedColumn<String> sentenceId = GeneratedColumn<String>(
    'sentence_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES sentences(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [claimId, sentenceId, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'summary_claim_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<SummaryClaimSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('claim_id')) {
      context.handle(
        _claimIdMeta,
        claimId.isAcceptableOrUnknown(data['claim_id']!, _claimIdMeta),
      );
    } else if (isInserting) {
      context.missing(_claimIdMeta);
    }
    if (data.containsKey('sentence_id')) {
      context.handle(
        _sentenceIdMeta,
        sentenceId.isAcceptableOrUnknown(data['sentence_id']!, _sentenceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sentenceIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {claimId, sentenceId};
  @override
  SummaryClaimSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SummaryClaimSource(
      claimId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}claim_id'],
      )!,
      sentenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sentence_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $SummaryClaimSourcesTable createAlias(String alias) {
    return $SummaryClaimSourcesTable(attachedDatabase, alias);
  }
}

class SummaryClaimSource extends DataClass
    implements Insertable<SummaryClaimSource> {
  final String claimId;
  final String sentenceId;
  final int position;
  const SummaryClaimSource({
    required this.claimId,
    required this.sentenceId,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['claim_id'] = Variable<String>(claimId);
    map['sentence_id'] = Variable<String>(sentenceId);
    map['position'] = Variable<int>(position);
    return map;
  }

  SummaryClaimSourcesCompanion toCompanion(bool nullToAbsent) {
    return SummaryClaimSourcesCompanion(
      claimId: Value(claimId),
      sentenceId: Value(sentenceId),
      position: Value(position),
    );
  }

  factory SummaryClaimSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SummaryClaimSource(
      claimId: serializer.fromJson<String>(json['claimId']),
      sentenceId: serializer.fromJson<String>(json['sentenceId']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'claimId': serializer.toJson<String>(claimId),
      'sentenceId': serializer.toJson<String>(sentenceId),
      'position': serializer.toJson<int>(position),
    };
  }

  SummaryClaimSource copyWith({
    String? claimId,
    String? sentenceId,
    int? position,
  }) => SummaryClaimSource(
    claimId: claimId ?? this.claimId,
    sentenceId: sentenceId ?? this.sentenceId,
    position: position ?? this.position,
  );
  SummaryClaimSource copyWithCompanion(SummaryClaimSourcesCompanion data) {
    return SummaryClaimSource(
      claimId: data.claimId.present ? data.claimId.value : this.claimId,
      sentenceId: data.sentenceId.present
          ? data.sentenceId.value
          : this.sentenceId,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SummaryClaimSource(')
          ..write('claimId: $claimId, ')
          ..write('sentenceId: $sentenceId, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(claimId, sentenceId, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SummaryClaimSource &&
          other.claimId == this.claimId &&
          other.sentenceId == this.sentenceId &&
          other.position == this.position);
}

class SummaryClaimSourcesCompanion extends UpdateCompanion<SummaryClaimSource> {
  final Value<String> claimId;
  final Value<String> sentenceId;
  final Value<int> position;
  final Value<int> rowid;
  const SummaryClaimSourcesCompanion({
    this.claimId = const Value.absent(),
    this.sentenceId = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SummaryClaimSourcesCompanion.insert({
    required String claimId,
    required String sentenceId,
    required int position,
    this.rowid = const Value.absent(),
  }) : claimId = Value(claimId),
       sentenceId = Value(sentenceId),
       position = Value(position);
  static Insertable<SummaryClaimSource> custom({
    Expression<String>? claimId,
    Expression<String>? sentenceId,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (claimId != null) 'claim_id': claimId,
      if (sentenceId != null) 'sentence_id': sentenceId,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SummaryClaimSourcesCompanion copyWith({
    Value<String>? claimId,
    Value<String>? sentenceId,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return SummaryClaimSourcesCompanion(
      claimId: claimId ?? this.claimId,
      sentenceId: sentenceId ?? this.sentenceId,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (claimId.present) {
      map['claim_id'] = Variable<String>(claimId.value);
    }
    if (sentenceId.present) {
      map['sentence_id'] = Variable<String>(sentenceId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SummaryClaimSourcesCompanion(')
          ..write('claimId: $claimId, ')
          ..write('sentenceId: $sentenceId, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SummaryRejectionsTable extends SummaryRejections
    with TableInfo<$SummaryRejectionsTable, SummaryRejection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SummaryRejectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryIdMeta = const VerificationMeta(
    'summaryId',
  );
  @override
  late final GeneratedColumn<String> summaryId = GeneratedColumn<String>(
    'summary_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES summaries(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _offendingTokenMeta = const VerificationMeta(
    'offendingToken',
  );
  @override
  late final GeneratedColumn<String> offendingToken = GeneratedColumn<String>(
    'offending_token',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    summaryId,
    position,
    content,
    reason,
    offendingToken,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'summary_rejections';
  @override
  VerificationContext validateIntegrity(
    Insertable<SummaryRejection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('summary_id')) {
      context.handle(
        _summaryIdMeta,
        summaryId.isAcceptableOrUnknown(data['summary_id']!, _summaryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_summaryIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('offending_token')) {
      context.handle(
        _offendingTokenMeta,
        offendingToken.isAcceptableOrUnknown(
          data['offending_token']!,
          _offendingTokenMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SummaryRejection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SummaryRejection(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      summaryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      offendingToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}offending_token'],
      ),
    );
  }

  @override
  $SummaryRejectionsTable createAlias(String alias) {
    return $SummaryRejectionsTable(attachedDatabase, alias);
  }
}

class SummaryRejection extends DataClass
    implements Insertable<SummaryRejection> {
  final String id;
  final String summaryId;
  final int position;
  final String content;
  final String reason;
  final String? offendingToken;
  const SummaryRejection({
    required this.id,
    required this.summaryId,
    required this.position,
    required this.content,
    required this.reason,
    this.offendingToken,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['summary_id'] = Variable<String>(summaryId);
    map['position'] = Variable<int>(position);
    map['content'] = Variable<String>(content);
    map['reason'] = Variable<String>(reason);
    if (!nullToAbsent || offendingToken != null) {
      map['offending_token'] = Variable<String>(offendingToken);
    }
    return map;
  }

  SummaryRejectionsCompanion toCompanion(bool nullToAbsent) {
    return SummaryRejectionsCompanion(
      id: Value(id),
      summaryId: Value(summaryId),
      position: Value(position),
      content: Value(content),
      reason: Value(reason),
      offendingToken: offendingToken == null && nullToAbsent
          ? const Value.absent()
          : Value(offendingToken),
    );
  }

  factory SummaryRejection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SummaryRejection(
      id: serializer.fromJson<String>(json['id']),
      summaryId: serializer.fromJson<String>(json['summaryId']),
      position: serializer.fromJson<int>(json['position']),
      content: serializer.fromJson<String>(json['content']),
      reason: serializer.fromJson<String>(json['reason']),
      offendingToken: serializer.fromJson<String?>(json['offendingToken']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'summaryId': serializer.toJson<String>(summaryId),
      'position': serializer.toJson<int>(position),
      'content': serializer.toJson<String>(content),
      'reason': serializer.toJson<String>(reason),
      'offendingToken': serializer.toJson<String?>(offendingToken),
    };
  }

  SummaryRejection copyWith({
    String? id,
    String? summaryId,
    int? position,
    String? content,
    String? reason,
    Value<String?> offendingToken = const Value.absent(),
  }) => SummaryRejection(
    id: id ?? this.id,
    summaryId: summaryId ?? this.summaryId,
    position: position ?? this.position,
    content: content ?? this.content,
    reason: reason ?? this.reason,
    offendingToken: offendingToken.present
        ? offendingToken.value
        : this.offendingToken,
  );
  SummaryRejection copyWithCompanion(SummaryRejectionsCompanion data) {
    return SummaryRejection(
      id: data.id.present ? data.id.value : this.id,
      summaryId: data.summaryId.present ? data.summaryId.value : this.summaryId,
      position: data.position.present ? data.position.value : this.position,
      content: data.content.present ? data.content.value : this.content,
      reason: data.reason.present ? data.reason.value : this.reason,
      offendingToken: data.offendingToken.present
          ? data.offendingToken.value
          : this.offendingToken,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SummaryRejection(')
          ..write('id: $id, ')
          ..write('summaryId: $summaryId, ')
          ..write('position: $position, ')
          ..write('content: $content, ')
          ..write('reason: $reason, ')
          ..write('offendingToken: $offendingToken')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, summaryId, position, content, reason, offendingToken);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SummaryRejection &&
          other.id == this.id &&
          other.summaryId == this.summaryId &&
          other.position == this.position &&
          other.content == this.content &&
          other.reason == this.reason &&
          other.offendingToken == this.offendingToken);
}

class SummaryRejectionsCompanion extends UpdateCompanion<SummaryRejection> {
  final Value<String> id;
  final Value<String> summaryId;
  final Value<int> position;
  final Value<String> content;
  final Value<String> reason;
  final Value<String?> offendingToken;
  final Value<int> rowid;
  const SummaryRejectionsCompanion({
    this.id = const Value.absent(),
    this.summaryId = const Value.absent(),
    this.position = const Value.absent(),
    this.content = const Value.absent(),
    this.reason = const Value.absent(),
    this.offendingToken = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SummaryRejectionsCompanion.insert({
    required String id,
    required String summaryId,
    required int position,
    required String content,
    required String reason,
    this.offendingToken = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       summaryId = Value(summaryId),
       position = Value(position),
       content = Value(content),
       reason = Value(reason);
  static Insertable<SummaryRejection> custom({
    Expression<String>? id,
    Expression<String>? summaryId,
    Expression<int>? position,
    Expression<String>? content,
    Expression<String>? reason,
    Expression<String>? offendingToken,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (summaryId != null) 'summary_id': summaryId,
      if (position != null) 'position': position,
      if (content != null) 'content': content,
      if (reason != null) 'reason': reason,
      if (offendingToken != null) 'offending_token': offendingToken,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SummaryRejectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? summaryId,
    Value<int>? position,
    Value<String>? content,
    Value<String>? reason,
    Value<String?>? offendingToken,
    Value<int>? rowid,
  }) {
    return SummaryRejectionsCompanion(
      id: id ?? this.id,
      summaryId: summaryId ?? this.summaryId,
      position: position ?? this.position,
      content: content ?? this.content,
      reason: reason ?? this.reason,
      offendingToken: offendingToken ?? this.offendingToken,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (summaryId.present) {
      map['summary_id'] = Variable<String>(summaryId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (offendingToken.present) {
      map['offending_token'] = Variable<String>(offendingToken.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SummaryRejectionsCompanion(')
          ..write('id: $id, ')
          ..write('summaryId: $summaryId, ')
          ..write('position: $position, ')
          ..write('content: $content, ')
          ..write('reason: $reason, ')
          ..write('offendingToken: $offendingToken, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SummaryGapsTable extends SummaryGaps
    with TableInfo<$SummaryGapsTable, SummaryGap> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SummaryGapsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryIdMeta = const VerificationMeta(
    'summaryId',
  );
  @override
  late final GeneratedColumn<String> summaryId = GeneratedColumn<String>(
    'summary_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES summaries(id) ON DELETE CASCADE',
  );
  static const VerificationMeta _firstSentenceNumberMeta =
      const VerificationMeta('firstSentenceNumber');
  @override
  late final GeneratedColumn<int> firstSentenceNumber = GeneratedColumn<int>(
    'first_sentence_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSentenceNumberMeta =
      const VerificationMeta('lastSentenceNumber');
  @override
  late final GeneratedColumn<int> lastSentenceNumber = GeneratedColumn<int>(
    'last_sentence_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    summaryId,
    firstSentenceNumber,
    lastSentenceNumber,
    reason,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'summary_gaps';
  @override
  VerificationContext validateIntegrity(
    Insertable<SummaryGap> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('summary_id')) {
      context.handle(
        _summaryIdMeta,
        summaryId.isAcceptableOrUnknown(data['summary_id']!, _summaryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_summaryIdMeta);
    }
    if (data.containsKey('first_sentence_number')) {
      context.handle(
        _firstSentenceNumberMeta,
        firstSentenceNumber.isAcceptableOrUnknown(
          data['first_sentence_number']!,
          _firstSentenceNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_firstSentenceNumberMeta);
    }
    if (data.containsKey('last_sentence_number')) {
      context.handle(
        _lastSentenceNumberMeta,
        lastSentenceNumber.isAcceptableOrUnknown(
          data['last_sentence_number']!,
          _lastSentenceNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastSentenceNumberMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SummaryGap map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SummaryGap(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      summaryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_id'],
      )!,
      firstSentenceNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}first_sentence_number'],
      )!,
      lastSentenceNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_sentence_number'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
    );
  }

  @override
  $SummaryGapsTable createAlias(String alias) {
    return $SummaryGapsTable(attachedDatabase, alias);
  }
}

class SummaryGap extends DataClass implements Insertable<SummaryGap> {
  final String id;
  final String summaryId;
  final int firstSentenceNumber;
  final int lastSentenceNumber;
  final String reason;
  const SummaryGap({
    required this.id,
    required this.summaryId,
    required this.firstSentenceNumber,
    required this.lastSentenceNumber,
    required this.reason,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['summary_id'] = Variable<String>(summaryId);
    map['first_sentence_number'] = Variable<int>(firstSentenceNumber);
    map['last_sentence_number'] = Variable<int>(lastSentenceNumber);
    map['reason'] = Variable<String>(reason);
    return map;
  }

  SummaryGapsCompanion toCompanion(bool nullToAbsent) {
    return SummaryGapsCompanion(
      id: Value(id),
      summaryId: Value(summaryId),
      firstSentenceNumber: Value(firstSentenceNumber),
      lastSentenceNumber: Value(lastSentenceNumber),
      reason: Value(reason),
    );
  }

  factory SummaryGap.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SummaryGap(
      id: serializer.fromJson<String>(json['id']),
      summaryId: serializer.fromJson<String>(json['summaryId']),
      firstSentenceNumber: serializer.fromJson<int>(
        json['firstSentenceNumber'],
      ),
      lastSentenceNumber: serializer.fromJson<int>(json['lastSentenceNumber']),
      reason: serializer.fromJson<String>(json['reason']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'summaryId': serializer.toJson<String>(summaryId),
      'firstSentenceNumber': serializer.toJson<int>(firstSentenceNumber),
      'lastSentenceNumber': serializer.toJson<int>(lastSentenceNumber),
      'reason': serializer.toJson<String>(reason),
    };
  }

  SummaryGap copyWith({
    String? id,
    String? summaryId,
    int? firstSentenceNumber,
    int? lastSentenceNumber,
    String? reason,
  }) => SummaryGap(
    id: id ?? this.id,
    summaryId: summaryId ?? this.summaryId,
    firstSentenceNumber: firstSentenceNumber ?? this.firstSentenceNumber,
    lastSentenceNumber: lastSentenceNumber ?? this.lastSentenceNumber,
    reason: reason ?? this.reason,
  );
  SummaryGap copyWithCompanion(SummaryGapsCompanion data) {
    return SummaryGap(
      id: data.id.present ? data.id.value : this.id,
      summaryId: data.summaryId.present ? data.summaryId.value : this.summaryId,
      firstSentenceNumber: data.firstSentenceNumber.present
          ? data.firstSentenceNumber.value
          : this.firstSentenceNumber,
      lastSentenceNumber: data.lastSentenceNumber.present
          ? data.lastSentenceNumber.value
          : this.lastSentenceNumber,
      reason: data.reason.present ? data.reason.value : this.reason,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SummaryGap(')
          ..write('id: $id, ')
          ..write('summaryId: $summaryId, ')
          ..write('firstSentenceNumber: $firstSentenceNumber, ')
          ..write('lastSentenceNumber: $lastSentenceNumber, ')
          ..write('reason: $reason')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    summaryId,
    firstSentenceNumber,
    lastSentenceNumber,
    reason,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SummaryGap &&
          other.id == this.id &&
          other.summaryId == this.summaryId &&
          other.firstSentenceNumber == this.firstSentenceNumber &&
          other.lastSentenceNumber == this.lastSentenceNumber &&
          other.reason == this.reason);
}

class SummaryGapsCompanion extends UpdateCompanion<SummaryGap> {
  final Value<String> id;
  final Value<String> summaryId;
  final Value<int> firstSentenceNumber;
  final Value<int> lastSentenceNumber;
  final Value<String> reason;
  final Value<int> rowid;
  const SummaryGapsCompanion({
    this.id = const Value.absent(),
    this.summaryId = const Value.absent(),
    this.firstSentenceNumber = const Value.absent(),
    this.lastSentenceNumber = const Value.absent(),
    this.reason = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SummaryGapsCompanion.insert({
    required String id,
    required String summaryId,
    required int firstSentenceNumber,
    required int lastSentenceNumber,
    required String reason,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       summaryId = Value(summaryId),
       firstSentenceNumber = Value(firstSentenceNumber),
       lastSentenceNumber = Value(lastSentenceNumber),
       reason = Value(reason);
  static Insertable<SummaryGap> custom({
    Expression<String>? id,
    Expression<String>? summaryId,
    Expression<int>? firstSentenceNumber,
    Expression<int>? lastSentenceNumber,
    Expression<String>? reason,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (summaryId != null) 'summary_id': summaryId,
      if (firstSentenceNumber != null)
        'first_sentence_number': firstSentenceNumber,
      if (lastSentenceNumber != null)
        'last_sentence_number': lastSentenceNumber,
      if (reason != null) 'reason': reason,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SummaryGapsCompanion copyWith({
    Value<String>? id,
    Value<String>? summaryId,
    Value<int>? firstSentenceNumber,
    Value<int>? lastSentenceNumber,
    Value<String>? reason,
    Value<int>? rowid,
  }) {
    return SummaryGapsCompanion(
      id: id ?? this.id,
      summaryId: summaryId ?? this.summaryId,
      firstSentenceNumber: firstSentenceNumber ?? this.firstSentenceNumber,
      lastSentenceNumber: lastSentenceNumber ?? this.lastSentenceNumber,
      reason: reason ?? this.reason,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (summaryId.present) {
      map['summary_id'] = Variable<String>(summaryId.value);
    }
    if (firstSentenceNumber.present) {
      map['first_sentence_number'] = Variable<int>(firstSentenceNumber.value);
    }
    if (lastSentenceNumber.present) {
      map['last_sentence_number'] = Variable<int>(lastSentenceNumber.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SummaryGapsCompanion(')
          ..write('id: $id, ')
          ..write('summaryId: $summaryId, ')
          ..write('firstSentenceNumber: $firstSentenceNumber, ')
          ..write('lastSentenceNumber: $lastSentenceNumber, ')
          ..write('reason: $reason, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$EchoNoteDatabase extends GeneratedDatabase {
  _$EchoNoteDatabase(QueryExecutor e) : super(e);
  $EchoNoteDatabaseManager get managers => $EchoNoteDatabaseManager(this);
  late final $ProjectsTable projects = $ProjectsTable(this);
  late final $RecordingsTable recordings = $RecordingsTable(this);
  late final $SegmentsTable segments = $SegmentsTable(this);
  late final $SentencesTable sentences = $SentencesTable(this);
  late final $SummariesTable summaries = $SummariesTable(this);
  late final $SummaryClaimsTable summaryClaims = $SummaryClaimsTable(this);
  late final $SummaryClaimSourcesTable summaryClaimSources =
      $SummaryClaimSourcesTable(this);
  late final $SummaryRejectionsTable summaryRejections =
      $SummaryRejectionsTable(this);
  late final $SummaryGapsTable summaryGaps = $SummaryGapsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    projects,
    recordings,
    segments,
    sentences,
    summaries,
    summaryClaims,
    summaryClaimSources,
    summaryRejections,
    summaryGaps,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'projects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('recordings', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recordings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('segments', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recordings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('sentences', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'segments',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('sentences', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recordings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('summaries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'summaries',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('summary_claims', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'summary_claims',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('summary_claim_sources', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'sentences',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('summary_claim_sources', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'summaries',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('summary_rejections', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'summaries',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('summary_gaps', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ProjectsTableCreateCompanionBuilder =
    ProjectsCompanion Function({
      required String id,
      required String name,
      required DateTime createdAt,
      required String storagePath,
      Value<String> defaultLanguage,
      Value<int> rowid,
    });
typedef $$ProjectsTableUpdateCompanionBuilder =
    ProjectsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<String> storagePath,
      Value<String> defaultLanguage,
      Value<int> rowid,
    });

final class $$ProjectsTableReferences
    extends BaseReferences<_$EchoNoteDatabase, $ProjectsTable, Project> {
  $$ProjectsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RecordingsTable, List<Recording>>
  _recordingsRefsTable(_$EchoNoteDatabase db) => MultiTypedResultKey.fromTable(
    db.recordings,
    aliasName: $_aliasNameGenerator(db.projects.id, db.recordings.projectId),
  );

  $$RecordingsTableProcessedTableManager get recordingsRefs {
    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_recordingsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ProjectsTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $ProjectsTable> {
  $$ProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultLanguage => $composableBuilder(
    column: $table.defaultLanguage,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> recordingsRefs(
    Expression<bool> Function($$RecordingsTableFilterComposer f) f,
  ) {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProjectsTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $ProjectsTable> {
  $$ProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultLanguage => $composableBuilder(
    column: $table.defaultLanguage,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectsTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $ProjectsTable> {
  $$ProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get defaultLanguage => $composableBuilder(
    column: $table.defaultLanguage,
    builder: (column) => column,
  );

  Expression<T> recordingsRefs<T extends Object>(
    Expression<T> Function($$RecordingsTableAnnotationComposer a) f,
  ) {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProjectsTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $ProjectsTable,
          Project,
          $$ProjectsTableFilterComposer,
          $$ProjectsTableOrderingComposer,
          $$ProjectsTableAnnotationComposer,
          $$ProjectsTableCreateCompanionBuilder,
          $$ProjectsTableUpdateCompanionBuilder,
          (Project, $$ProjectsTableReferences),
          Project,
          PrefetchHooks Function({bool recordingsRefs})
        > {
  $$ProjectsTableTableManager(_$EchoNoteDatabase db, $ProjectsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> storagePath = const Value.absent(),
                Value<String> defaultLanguage = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion(
                id: id,
                name: name,
                createdAt: createdAt,
                storagePath: storagePath,
                defaultLanguage: defaultLanguage,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required DateTime createdAt,
                required String storagePath,
                Value<String> defaultLanguage = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion.insert(
                id: id,
                name: name,
                createdAt: createdAt,
                storagePath: storagePath,
                defaultLanguage: defaultLanguage,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ProjectsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordingsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (recordingsRefs) db.recordings],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (recordingsRefs)
                    await $_getPrefetchedData<
                      Project,
                      $ProjectsTable,
                      Recording
                    >(
                      currentTable: table,
                      referencedTable: $$ProjectsTableReferences
                          ._recordingsRefsTable(db),
                      managerFromTypedResult: (p0) => $$ProjectsTableReferences(
                        db,
                        table,
                        p0,
                      ).recordingsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.projectId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $ProjectsTable,
      Project,
      $$ProjectsTableFilterComposer,
      $$ProjectsTableOrderingComposer,
      $$ProjectsTableAnnotationComposer,
      $$ProjectsTableCreateCompanionBuilder,
      $$ProjectsTableUpdateCompanionBuilder,
      (Project, $$ProjectsTableReferences),
      Project,
      PrefetchHooks Function({bool recordingsRefs})
    >;
typedef $$RecordingsTableCreateCompanionBuilder =
    RecordingsCompanion Function({
      required String id,
      required String projectId,
      required String title,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      Value<int> durationMs,
      Value<String> status,
      Value<int> sampleRate,
      Value<int> channels,
      Value<int> rowid,
    });
typedef $$RecordingsTableUpdateCompanionBuilder =
    RecordingsCompanion Function({
      Value<String> id,
      Value<String> projectId,
      Value<String> title,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<int> durationMs,
      Value<String> status,
      Value<int> sampleRate,
      Value<int> channels,
      Value<int> rowid,
    });

final class $$RecordingsTableReferences
    extends BaseReferences<_$EchoNoteDatabase, $RecordingsTable, Recording> {
  $$RecordingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProjectsTable _projectIdTable(_$EchoNoteDatabase db) =>
      db.projects.createAlias(
        $_aliasNameGenerator(db.recordings.projectId, db.projects.id),
      );

  $$ProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<String>('project_id')!;

    final manager = $$ProjectsTableTableManager(
      $_db,
      $_db.projects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$SegmentsTable, List<Segment>> _segmentsRefsTable(
    _$EchoNoteDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.segments,
    aliasName: $_aliasNameGenerator(db.recordings.id, db.segments.recordingId),
  );

  $$SegmentsTableProcessedTableManager get segmentsRefs {
    final manager = $$SegmentsTableTableManager(
      $_db,
      $_db.segments,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_segmentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SentencesTable, List<Sentence>>
  _sentencesRefsTable(_$EchoNoteDatabase db) => MultiTypedResultKey.fromTable(
    db.sentences,
    aliasName: $_aliasNameGenerator(db.recordings.id, db.sentences.recordingId),
  );

  $$SentencesTableProcessedTableManager get sentencesRefs {
    final manager = $$SentencesTableTableManager(
      $_db,
      $_db.sentences,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_sentencesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SummariesTable, List<Summary>>
  _summariesRefsTable(_$EchoNoteDatabase db) => MultiTypedResultKey.fromTable(
    db.summaries,
    aliasName: $_aliasNameGenerator(db.recordings.id, db.summaries.recordingId),
  );

  $$SummariesTableProcessedTableManager get summariesRefs {
    final manager = $$SummariesTableTableManager(
      $_db,
      $_db.summaries,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_summariesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RecordingsTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $RecordingsTable> {
  $$RecordingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnFilters(column),
  );

  $$ProjectsTableFilterComposer get projectId {
    final $$ProjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableFilterComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> segmentsRefs(
    Expression<bool> Function($$SegmentsTableFilterComposer f) f,
  ) {
    final $$SegmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableFilterComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> sentencesRefs(
    Expression<bool> Function($$SentencesTableFilterComposer f) f,
  ) {
    final $$SentencesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sentences,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SentencesTableFilterComposer(
            $db: $db,
            $table: $db.sentences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> summariesRefs(
    Expression<bool> Function($$SummariesTableFilterComposer f) f,
  ) {
    final $$SummariesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableFilterComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordingsTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $RecordingsTable> {
  $$RecordingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProjectsTableOrderingComposer get projectId {
    final $$ProjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableOrderingComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecordingsTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $RecordingsTable> {
  $$RecordingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get channels =>
      $composableBuilder(column: $table.channels, builder: (column) => column);

  $$ProjectsTableAnnotationComposer get projectId {
    final $$ProjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> segmentsRefs<T extends Object>(
    Expression<T> Function($$SegmentsTableAnnotationComposer a) f,
  ) {
    final $$SegmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> sentencesRefs<T extends Object>(
    Expression<T> Function($$SentencesTableAnnotationComposer a) f,
  ) {
    final $$SentencesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sentences,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SentencesTableAnnotationComposer(
            $db: $db,
            $table: $db.sentences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> summariesRefs<T extends Object>(
    Expression<T> Function($$SummariesTableAnnotationComposer a) f,
  ) {
    final $$SummariesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.recordingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableAnnotationComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordingsTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $RecordingsTable,
          Recording,
          $$RecordingsTableFilterComposer,
          $$RecordingsTableOrderingComposer,
          $$RecordingsTableAnnotationComposer,
          $$RecordingsTableCreateCompanionBuilder,
          $$RecordingsTableUpdateCompanionBuilder,
          (Recording, $$RecordingsTableReferences),
          Recording,
          PrefetchHooks Function({
            bool projectId,
            bool segmentsRefs,
            bool sentencesRefs,
            bool summariesRefs,
          })
        > {
  $$RecordingsTableTableManager(_$EchoNoteDatabase db, $RecordingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> projectId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> sampleRate = const Value.absent(),
                Value<int> channels = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingsCompanion(
                id: id,
                projectId: projectId,
                title: title,
                startedAt: startedAt,
                endedAt: endedAt,
                durationMs: durationMs,
                status: status,
                sampleRate: sampleRate,
                channels: channels,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String projectId,
                required String title,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> sampleRate = const Value.absent(),
                Value<int> channels = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingsCompanion.insert(
                id: id,
                projectId: projectId,
                title: title,
                startedAt: startedAt,
                endedAt: endedAt,
                durationMs: durationMs,
                status: status,
                sampleRate: sampleRate,
                channels: channels,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RecordingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                projectId = false,
                segmentsRefs = false,
                sentencesRefs = false,
                summariesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (segmentsRefs) db.segments,
                    if (sentencesRefs) db.sentences,
                    if (summariesRefs) db.summaries,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (projectId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.projectId,
                                    referencedTable: $$RecordingsTableReferences
                                        ._projectIdTable(db),
                                    referencedColumn:
                                        $$RecordingsTableReferences
                                            ._projectIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (segmentsRefs)
                        await $_getPrefetchedData<
                          Recording,
                          $RecordingsTable,
                          Segment
                        >(
                          currentTable: table,
                          referencedTable: $$RecordingsTableReferences
                              ._segmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordingsTableReferences(
                                db,
                                table,
                                p0,
                              ).segmentsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.recordingId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (sentencesRefs)
                        await $_getPrefetchedData<
                          Recording,
                          $RecordingsTable,
                          Sentence
                        >(
                          currentTable: table,
                          referencedTable: $$RecordingsTableReferences
                              ._sentencesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordingsTableReferences(
                                db,
                                table,
                                p0,
                              ).sentencesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.recordingId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (summariesRefs)
                        await $_getPrefetchedData<
                          Recording,
                          $RecordingsTable,
                          Summary
                        >(
                          currentTable: table,
                          referencedTable: $$RecordingsTableReferences
                              ._summariesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordingsTableReferences(
                                db,
                                table,
                                p0,
                              ).summariesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.recordingId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RecordingsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $RecordingsTable,
      Recording,
      $$RecordingsTableFilterComposer,
      $$RecordingsTableOrderingComposer,
      $$RecordingsTableAnnotationComposer,
      $$RecordingsTableCreateCompanionBuilder,
      $$RecordingsTableUpdateCompanionBuilder,
      (Recording, $$RecordingsTableReferences),
      Recording,
      PrefetchHooks Function({
        bool projectId,
        bool segmentsRefs,
        bool sentencesRefs,
        bool summariesRefs,
      })
    >;
typedef $$SegmentsTableCreateCompanionBuilder =
    SegmentsCompanion Function({
      required String id,
      required String recordingId,
      required int index,
      required String filePath,
      required int startMs,
      required int endMs,
      Value<int> byteSize,
      Value<String?> sha256,
      Value<bool> finalized,
      Value<String> transcriptionStatus,
      Value<int> transcriptionAttempts,
      Value<int> rowid,
    });
typedef $$SegmentsTableUpdateCompanionBuilder =
    SegmentsCompanion Function({
      Value<String> id,
      Value<String> recordingId,
      Value<int> index,
      Value<String> filePath,
      Value<int> startMs,
      Value<int> endMs,
      Value<int> byteSize,
      Value<String?> sha256,
      Value<bool> finalized,
      Value<String> transcriptionStatus,
      Value<int> transcriptionAttempts,
      Value<int> rowid,
    });

final class $$SegmentsTableReferences
    extends BaseReferences<_$EchoNoteDatabase, $SegmentsTable, Segment> {
  $$SegmentsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordingsTable _recordingIdTable(_$EchoNoteDatabase db) =>
      db.recordings.createAlias(
        $_aliasNameGenerator(db.segments.recordingId, db.recordings.id),
      );

  $$RecordingsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$SentencesTable, List<Sentence>>
  _sentencesRefsTable(_$EchoNoteDatabase db) => MultiTypedResultKey.fromTable(
    db.sentences,
    aliasName: $_aliasNameGenerator(db.segments.id, db.sentences.segmentId),
  );

  $$SentencesTableProcessedTableManager get sentencesRefs {
    final manager = $$SentencesTableTableManager(
      $_db,
      $_db.sentences,
    ).filter((f) => f.segmentId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_sentencesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SegmentsTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $SegmentsTable> {
  $$SegmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get finalized => $composableBuilder(
    column: $table.finalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transcriptionStatus => $composableBuilder(
    column: $table.transcriptionStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get transcriptionAttempts => $composableBuilder(
    column: $table.transcriptionAttempts,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordingsTableFilterComposer get recordingId {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> sentencesRefs(
    Expression<bool> Function($$SentencesTableFilterComposer f) f,
  ) {
    final $$SentencesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sentences,
      getReferencedColumn: (t) => t.segmentId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SentencesTableFilterComposer(
            $db: $db,
            $table: $db.sentences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SegmentsTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $SegmentsTable> {
  $$SegmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get finalized => $composableBuilder(
    column: $table.finalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transcriptionStatus => $composableBuilder(
    column: $table.transcriptionStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get transcriptionAttempts => $composableBuilder(
    column: $table.transcriptionAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordingsTableOrderingComposer get recordingId {
    final $$RecordingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableOrderingComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SegmentsTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $SegmentsTable> {
  $$SegmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => column);

  GeneratedColumn<int> get byteSize =>
      $composableBuilder(column: $table.byteSize, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<bool> get finalized =>
      $composableBuilder(column: $table.finalized, builder: (column) => column);

  GeneratedColumn<String> get transcriptionStatus => $composableBuilder(
    column: $table.transcriptionStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get transcriptionAttempts => $composableBuilder(
    column: $table.transcriptionAttempts,
    builder: (column) => column,
  );

  $$RecordingsTableAnnotationComposer get recordingId {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> sentencesRefs<T extends Object>(
    Expression<T> Function($$SentencesTableAnnotationComposer a) f,
  ) {
    final $$SentencesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sentences,
      getReferencedColumn: (t) => t.segmentId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SentencesTableAnnotationComposer(
            $db: $db,
            $table: $db.sentences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SegmentsTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $SegmentsTable,
          Segment,
          $$SegmentsTableFilterComposer,
          $$SegmentsTableOrderingComposer,
          $$SegmentsTableAnnotationComposer,
          $$SegmentsTableCreateCompanionBuilder,
          $$SegmentsTableUpdateCompanionBuilder,
          (Segment, $$SegmentsTableReferences),
          Segment,
          PrefetchHooks Function({bool recordingId, bool sentencesRefs})
        > {
  $$SegmentsTableTableManager(_$EchoNoteDatabase db, $SegmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SegmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SegmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SegmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> recordingId = const Value.absent(),
                Value<int> index = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<int> endMs = const Value.absent(),
                Value<int> byteSize = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<bool> finalized = const Value.absent(),
                Value<String> transcriptionStatus = const Value.absent(),
                Value<int> transcriptionAttempts = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SegmentsCompanion(
                id: id,
                recordingId: recordingId,
                index: index,
                filePath: filePath,
                startMs: startMs,
                endMs: endMs,
                byteSize: byteSize,
                sha256: sha256,
                finalized: finalized,
                transcriptionStatus: transcriptionStatus,
                transcriptionAttempts: transcriptionAttempts,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String recordingId,
                required int index,
                required String filePath,
                required int startMs,
                required int endMs,
                Value<int> byteSize = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<bool> finalized = const Value.absent(),
                Value<String> transcriptionStatus = const Value.absent(),
                Value<int> transcriptionAttempts = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SegmentsCompanion.insert(
                id: id,
                recordingId: recordingId,
                index: index,
                filePath: filePath,
                startMs: startMs,
                endMs: endMs,
                byteSize: byteSize,
                sha256: sha256,
                finalized: finalized,
                transcriptionStatus: transcriptionStatus,
                transcriptionAttempts: transcriptionAttempts,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SegmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({recordingId = false, sentencesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [if (sentencesRefs) db.sentences],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (recordingId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.recordingId,
                                    referencedTable: $$SegmentsTableReferences
                                        ._recordingIdTable(db),
                                    referencedColumn: $$SegmentsTableReferences
                                        ._recordingIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (sentencesRefs)
                        await $_getPrefetchedData<
                          Segment,
                          $SegmentsTable,
                          Sentence
                        >(
                          currentTable: table,
                          referencedTable: $$SegmentsTableReferences
                              ._sentencesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SegmentsTableReferences(
                                db,
                                table,
                                p0,
                              ).sentencesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.segmentId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SegmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $SegmentsTable,
      Segment,
      $$SegmentsTableFilterComposer,
      $$SegmentsTableOrderingComposer,
      $$SegmentsTableAnnotationComposer,
      $$SegmentsTableCreateCompanionBuilder,
      $$SegmentsTableUpdateCompanionBuilder,
      (Segment, $$SegmentsTableReferences),
      Segment,
      PrefetchHooks Function({bool recordingId, bool sentencesRefs})
    >;
typedef $$SentencesTableCreateCompanionBuilder =
    SentencesCompanion Function({
      required String id,
      required String recordingId,
      required String segmentId,
      required String content,
      required int startMs,
      required int endMs,
      required double confidence,
      required String audioSegmentId,
      required int audioOffsetMs,
      Value<bool> isUncertain,
      Value<String> model,
      Value<bool> editedByUser,
      Value<int> rowid,
    });
typedef $$SentencesTableUpdateCompanionBuilder =
    SentencesCompanion Function({
      Value<String> id,
      Value<String> recordingId,
      Value<String> segmentId,
      Value<String> content,
      Value<int> startMs,
      Value<int> endMs,
      Value<double> confidence,
      Value<String> audioSegmentId,
      Value<int> audioOffsetMs,
      Value<bool> isUncertain,
      Value<String> model,
      Value<bool> editedByUser,
      Value<int> rowid,
    });

final class $$SentencesTableReferences
    extends BaseReferences<_$EchoNoteDatabase, $SentencesTable, Sentence> {
  $$SentencesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordingsTable _recordingIdTable(_$EchoNoteDatabase db) =>
      db.recordings.createAlias(
        $_aliasNameGenerator(db.sentences.recordingId, db.recordings.id),
      );

  $$RecordingsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $SegmentsTable _segmentIdTable(_$EchoNoteDatabase db) =>
      db.segments.createAlias(
        $_aliasNameGenerator(db.sentences.segmentId, db.segments.id),
      );

  $$SegmentsTableProcessedTableManager get segmentId {
    final $_column = $_itemColumn<String>('segment_id')!;

    final manager = $$SegmentsTableTableManager(
      $_db,
      $_db.segments,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_segmentIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $SummaryClaimSourcesTable,
    List<SummaryClaimSource>
  >
  _summaryClaimSourcesRefsTable(_$EchoNoteDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.summaryClaimSources,
        aliasName: $_aliasNameGenerator(
          db.sentences.id,
          db.summaryClaimSources.sentenceId,
        ),
      );

  $$SummaryClaimSourcesTableProcessedTableManager get summaryClaimSourcesRefs {
    final manager = $$SummaryClaimSourcesTableTableManager(
      $_db,
      $_db.summaryClaimSources,
    ).filter((f) => f.sentenceId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _summaryClaimSourcesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SentencesTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $SentencesTable> {
  $$SentencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get audioSegmentId => $composableBuilder(
    column: $table.audioSegmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get audioOffsetMs => $composableBuilder(
    column: $table.audioOffsetMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isUncertain => $composableBuilder(
    column: $table.isUncertain,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get editedByUser => $composableBuilder(
    column: $table.editedByUser,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordingsTableFilterComposer get recordingId {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SegmentsTableFilterComposer get segmentId {
    final $$SegmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.segmentId,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableFilterComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> summaryClaimSourcesRefs(
    Expression<bool> Function($$SummaryClaimSourcesTableFilterComposer f) f,
  ) {
    final $$SummaryClaimSourcesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaryClaimSources,
      getReferencedColumn: (t) => t.sentenceId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryClaimSourcesTableFilterComposer(
            $db: $db,
            $table: $db.summaryClaimSources,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SentencesTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $SentencesTable> {
  $$SentencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get audioSegmentId => $composableBuilder(
    column: $table.audioSegmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get audioOffsetMs => $composableBuilder(
    column: $table.audioOffsetMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isUncertain => $composableBuilder(
    column: $table.isUncertain,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get editedByUser => $composableBuilder(
    column: $table.editedByUser,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordingsTableOrderingComposer get recordingId {
    final $$RecordingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableOrderingComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SegmentsTableOrderingComposer get segmentId {
    final $$SegmentsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.segmentId,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableOrderingComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SentencesTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $SentencesTable> {
  $$SentencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get audioSegmentId => $composableBuilder(
    column: $table.audioSegmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get audioOffsetMs => $composableBuilder(
    column: $table.audioOffsetMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isUncertain => $composableBuilder(
    column: $table.isUncertain,
    builder: (column) => column,
  );

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<bool> get editedByUser => $composableBuilder(
    column: $table.editedByUser,
    builder: (column) => column,
  );

  $$RecordingsTableAnnotationComposer get recordingId {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SegmentsTableAnnotationComposer get segmentId {
    final $$SegmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.segmentId,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> summaryClaimSourcesRefs<T extends Object>(
    Expression<T> Function($$SummaryClaimSourcesTableAnnotationComposer a) f,
  ) {
    final $$SummaryClaimSourcesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.summaryClaimSources,
          getReferencedColumn: (t) => t.sentenceId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SummaryClaimSourcesTableAnnotationComposer(
                $db: $db,
                $table: $db.summaryClaimSources,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$SentencesTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $SentencesTable,
          Sentence,
          $$SentencesTableFilterComposer,
          $$SentencesTableOrderingComposer,
          $$SentencesTableAnnotationComposer,
          $$SentencesTableCreateCompanionBuilder,
          $$SentencesTableUpdateCompanionBuilder,
          (Sentence, $$SentencesTableReferences),
          Sentence,
          PrefetchHooks Function({
            bool recordingId,
            bool segmentId,
            bool summaryClaimSourcesRefs,
          })
        > {
  $$SentencesTableTableManager(_$EchoNoteDatabase db, $SentencesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SentencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SentencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SentencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> recordingId = const Value.absent(),
                Value<String> segmentId = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<int> endMs = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String> audioSegmentId = const Value.absent(),
                Value<int> audioOffsetMs = const Value.absent(),
                Value<bool> isUncertain = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<bool> editedByUser = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SentencesCompanion(
                id: id,
                recordingId: recordingId,
                segmentId: segmentId,
                content: content,
                startMs: startMs,
                endMs: endMs,
                confidence: confidence,
                audioSegmentId: audioSegmentId,
                audioOffsetMs: audioOffsetMs,
                isUncertain: isUncertain,
                model: model,
                editedByUser: editedByUser,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String recordingId,
                required String segmentId,
                required String content,
                required int startMs,
                required int endMs,
                required double confidence,
                required String audioSegmentId,
                required int audioOffsetMs,
                Value<bool> isUncertain = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<bool> editedByUser = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SentencesCompanion.insert(
                id: id,
                recordingId: recordingId,
                segmentId: segmentId,
                content: content,
                startMs: startMs,
                endMs: endMs,
                confidence: confidence,
                audioSegmentId: audioSegmentId,
                audioOffsetMs: audioOffsetMs,
                isUncertain: isUncertain,
                model: model,
                editedByUser: editedByUser,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SentencesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                recordingId = false,
                segmentId = false,
                summaryClaimSourcesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (summaryClaimSourcesRefs) db.summaryClaimSources,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (recordingId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.recordingId,
                                    referencedTable: $$SentencesTableReferences
                                        ._recordingIdTable(db),
                                    referencedColumn: $$SentencesTableReferences
                                        ._recordingIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }
                        if (segmentId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.segmentId,
                                    referencedTable: $$SentencesTableReferences
                                        ._segmentIdTable(db),
                                    referencedColumn: $$SentencesTableReferences
                                        ._segmentIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (summaryClaimSourcesRefs)
                        await $_getPrefetchedData<
                          Sentence,
                          $SentencesTable,
                          SummaryClaimSource
                        >(
                          currentTable: table,
                          referencedTable: $$SentencesTableReferences
                              ._summaryClaimSourcesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SentencesTableReferences(
                                db,
                                table,
                                p0,
                              ).summaryClaimSourcesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sentenceId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SentencesTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $SentencesTable,
      Sentence,
      $$SentencesTableFilterComposer,
      $$SentencesTableOrderingComposer,
      $$SentencesTableAnnotationComposer,
      $$SentencesTableCreateCompanionBuilder,
      $$SentencesTableUpdateCompanionBuilder,
      (Sentence, $$SentencesTableReferences),
      Sentence,
      PrefetchHooks Function({
        bool recordingId,
        bool segmentId,
        bool summaryClaimSourcesRefs,
      })
    >;
typedef $$SummariesTableCreateCompanionBuilder =
    SummariesCompanion Function({
      required String id,
      required String recordingId,
      required String content,
      required DateTime createdAt,
      Value<String> level,
      Value<String> model,
      Value<String> basedOnTranscriptHash,
      Value<int> rowid,
    });
typedef $$SummariesTableUpdateCompanionBuilder =
    SummariesCompanion Function({
      Value<String> id,
      Value<String> recordingId,
      Value<String> content,
      Value<DateTime> createdAt,
      Value<String> level,
      Value<String> model,
      Value<String> basedOnTranscriptHash,
      Value<int> rowid,
    });

final class $$SummariesTableReferences
    extends BaseReferences<_$EchoNoteDatabase, $SummariesTable, Summary> {
  $$SummariesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordingsTable _recordingIdTable(_$EchoNoteDatabase db) =>
      db.recordings.createAlias(
        $_aliasNameGenerator(db.summaries.recordingId, db.recordings.id),
      );

  $$RecordingsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$SummaryClaimsTable, List<SummaryClaim>>
  _summaryClaimsRefsTable(_$EchoNoteDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.summaryClaims,
        aliasName: $_aliasNameGenerator(
          db.summaries.id,
          db.summaryClaims.summaryId,
        ),
      );

  $$SummaryClaimsTableProcessedTableManager get summaryClaimsRefs {
    final manager = $$SummaryClaimsTableTableManager(
      $_db,
      $_db.summaryClaims,
    ).filter((f) => f.summaryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_summaryClaimsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SummaryRejectionsTable, List<SummaryRejection>>
  _summaryRejectionsRefsTable(_$EchoNoteDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.summaryRejections,
        aliasName: $_aliasNameGenerator(
          db.summaries.id,
          db.summaryRejections.summaryId,
        ),
      );

  $$SummaryRejectionsTableProcessedTableManager get summaryRejectionsRefs {
    final manager = $$SummaryRejectionsTableTableManager(
      $_db,
      $_db.summaryRejections,
    ).filter((f) => f.summaryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _summaryRejectionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SummaryGapsTable, List<SummaryGap>>
  _summaryGapsRefsTable(_$EchoNoteDatabase db) => MultiTypedResultKey.fromTable(
    db.summaryGaps,
    aliasName: $_aliasNameGenerator(db.summaries.id, db.summaryGaps.summaryId),
  );

  $$SummaryGapsTableProcessedTableManager get summaryGapsRefs {
    final manager = $$SummaryGapsTableTableManager(
      $_db,
      $_db.summaryGaps,
    ).filter((f) => f.summaryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_summaryGapsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SummariesTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $SummariesTable> {
  $$SummariesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get basedOnTranscriptHash => $composableBuilder(
    column: $table.basedOnTranscriptHash,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordingsTableFilterComposer get recordingId {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> summaryClaimsRefs(
    Expression<bool> Function($$SummaryClaimsTableFilterComposer f) f,
  ) {
    final $$SummaryClaimsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaryClaims,
      getReferencedColumn: (t) => t.summaryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryClaimsTableFilterComposer(
            $db: $db,
            $table: $db.summaryClaims,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> summaryRejectionsRefs(
    Expression<bool> Function($$SummaryRejectionsTableFilterComposer f) f,
  ) {
    final $$SummaryRejectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaryRejections,
      getReferencedColumn: (t) => t.summaryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryRejectionsTableFilterComposer(
            $db: $db,
            $table: $db.summaryRejections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> summaryGapsRefs(
    Expression<bool> Function($$SummaryGapsTableFilterComposer f) f,
  ) {
    final $$SummaryGapsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaryGaps,
      getReferencedColumn: (t) => t.summaryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryGapsTableFilterComposer(
            $db: $db,
            $table: $db.summaryGaps,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SummariesTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $SummariesTable> {
  $$SummariesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get basedOnTranscriptHash => $composableBuilder(
    column: $table.basedOnTranscriptHash,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordingsTableOrderingComposer get recordingId {
    final $$RecordingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableOrderingComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummariesTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $SummariesTable> {
  $$SummariesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get basedOnTranscriptHash => $composableBuilder(
    column: $table.basedOnTranscriptHash,
    builder: (column) => column,
  );

  $$RecordingsTableAnnotationComposer get recordingId {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> summaryClaimsRefs<T extends Object>(
    Expression<T> Function($$SummaryClaimsTableAnnotationComposer a) f,
  ) {
    final $$SummaryClaimsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaryClaims,
      getReferencedColumn: (t) => t.summaryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryClaimsTableAnnotationComposer(
            $db: $db,
            $table: $db.summaryClaims,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> summaryRejectionsRefs<T extends Object>(
    Expression<T> Function($$SummaryRejectionsTableAnnotationComposer a) f,
  ) {
    final $$SummaryRejectionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.summaryRejections,
          getReferencedColumn: (t) => t.summaryId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SummaryRejectionsTableAnnotationComposer(
                $db: $db,
                $table: $db.summaryRejections,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> summaryGapsRefs<T extends Object>(
    Expression<T> Function($$SummaryGapsTableAnnotationComposer a) f,
  ) {
    final $$SummaryGapsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaryGaps,
      getReferencedColumn: (t) => t.summaryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryGapsTableAnnotationComposer(
            $db: $db,
            $table: $db.summaryGaps,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SummariesTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $SummariesTable,
          Summary,
          $$SummariesTableFilterComposer,
          $$SummariesTableOrderingComposer,
          $$SummariesTableAnnotationComposer,
          $$SummariesTableCreateCompanionBuilder,
          $$SummariesTableUpdateCompanionBuilder,
          (Summary, $$SummariesTableReferences),
          Summary,
          PrefetchHooks Function({
            bool recordingId,
            bool summaryClaimsRefs,
            bool summaryRejectionsRefs,
            bool summaryGapsRefs,
          })
        > {
  $$SummariesTableTableManager(_$EchoNoteDatabase db, $SummariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SummariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SummariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SummariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> recordingId = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> level = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String> basedOnTranscriptHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummariesCompanion(
                id: id,
                recordingId: recordingId,
                content: content,
                createdAt: createdAt,
                level: level,
                model: model,
                basedOnTranscriptHash: basedOnTranscriptHash,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String recordingId,
                required String content,
                required DateTime createdAt,
                Value<String> level = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String> basedOnTranscriptHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummariesCompanion.insert(
                id: id,
                recordingId: recordingId,
                content: content,
                createdAt: createdAt,
                level: level,
                model: model,
                basedOnTranscriptHash: basedOnTranscriptHash,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SummariesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                recordingId = false,
                summaryClaimsRefs = false,
                summaryRejectionsRefs = false,
                summaryGapsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (summaryClaimsRefs) db.summaryClaims,
                    if (summaryRejectionsRefs) db.summaryRejections,
                    if (summaryGapsRefs) db.summaryGaps,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (recordingId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.recordingId,
                                    referencedTable: $$SummariesTableReferences
                                        ._recordingIdTable(db),
                                    referencedColumn: $$SummariesTableReferences
                                        ._recordingIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (summaryClaimsRefs)
                        await $_getPrefetchedData<
                          Summary,
                          $SummariesTable,
                          SummaryClaim
                        >(
                          currentTable: table,
                          referencedTable: $$SummariesTableReferences
                              ._summaryClaimsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SummariesTableReferences(
                                db,
                                table,
                                p0,
                              ).summaryClaimsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.summaryId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (summaryRejectionsRefs)
                        await $_getPrefetchedData<
                          Summary,
                          $SummariesTable,
                          SummaryRejection
                        >(
                          currentTable: table,
                          referencedTable: $$SummariesTableReferences
                              ._summaryRejectionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SummariesTableReferences(
                                db,
                                table,
                                p0,
                              ).summaryRejectionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.summaryId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (summaryGapsRefs)
                        await $_getPrefetchedData<
                          Summary,
                          $SummariesTable,
                          SummaryGap
                        >(
                          currentTable: table,
                          referencedTable: $$SummariesTableReferences
                              ._summaryGapsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SummariesTableReferences(
                                db,
                                table,
                                p0,
                              ).summaryGapsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.summaryId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SummariesTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $SummariesTable,
      Summary,
      $$SummariesTableFilterComposer,
      $$SummariesTableOrderingComposer,
      $$SummariesTableAnnotationComposer,
      $$SummariesTableCreateCompanionBuilder,
      $$SummariesTableUpdateCompanionBuilder,
      (Summary, $$SummariesTableReferences),
      Summary,
      PrefetchHooks Function({
        bool recordingId,
        bool summaryClaimsRefs,
        bool summaryRejectionsRefs,
        bool summaryGapsRefs,
      })
    >;
typedef $$SummaryClaimsTableCreateCompanionBuilder =
    SummaryClaimsCompanion Function({
      required String id,
      required String summaryId,
      required int position,
      required String content,
      Value<bool> isUncertain,
      Value<int> rowid,
    });
typedef $$SummaryClaimsTableUpdateCompanionBuilder =
    SummaryClaimsCompanion Function({
      Value<String> id,
      Value<String> summaryId,
      Value<int> position,
      Value<String> content,
      Value<bool> isUncertain,
      Value<int> rowid,
    });

final class $$SummaryClaimsTableReferences
    extends
        BaseReferences<_$EchoNoteDatabase, $SummaryClaimsTable, SummaryClaim> {
  $$SummaryClaimsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SummariesTable _summaryIdTable(_$EchoNoteDatabase db) =>
      db.summaries.createAlias(
        $_aliasNameGenerator(db.summaryClaims.summaryId, db.summaries.id),
      );

  $$SummariesTableProcessedTableManager get summaryId {
    final $_column = $_itemColumn<String>('summary_id')!;

    final manager = $$SummariesTableTableManager(
      $_db,
      $_db.summaries,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_summaryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $SummaryClaimSourcesTable,
    List<SummaryClaimSource>
  >
  _summaryClaimSourcesRefsTable(_$EchoNoteDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.summaryClaimSources,
        aliasName: $_aliasNameGenerator(
          db.summaryClaims.id,
          db.summaryClaimSources.claimId,
        ),
      );

  $$SummaryClaimSourcesTableProcessedTableManager get summaryClaimSourcesRefs {
    final manager = $$SummaryClaimSourcesTableTableManager(
      $_db,
      $_db.summaryClaimSources,
    ).filter((f) => f.claimId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _summaryClaimSourcesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SummaryClaimsTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $SummaryClaimsTable> {
  $$SummaryClaimsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isUncertain => $composableBuilder(
    column: $table.isUncertain,
    builder: (column) => ColumnFilters(column),
  );

  $$SummariesTableFilterComposer get summaryId {
    final $$SummariesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableFilterComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> summaryClaimSourcesRefs(
    Expression<bool> Function($$SummaryClaimSourcesTableFilterComposer f) f,
  ) {
    final $$SummaryClaimSourcesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaryClaimSources,
      getReferencedColumn: (t) => t.claimId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryClaimSourcesTableFilterComposer(
            $db: $db,
            $table: $db.summaryClaimSources,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SummaryClaimsTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $SummaryClaimsTable> {
  $$SummaryClaimsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isUncertain => $composableBuilder(
    column: $table.isUncertain,
    builder: (column) => ColumnOrderings(column),
  );

  $$SummariesTableOrderingComposer get summaryId {
    final $$SummariesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableOrderingComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryClaimsTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $SummaryClaimsTable> {
  $$SummaryClaimsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<bool> get isUncertain => $composableBuilder(
    column: $table.isUncertain,
    builder: (column) => column,
  );

  $$SummariesTableAnnotationComposer get summaryId {
    final $$SummariesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableAnnotationComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> summaryClaimSourcesRefs<T extends Object>(
    Expression<T> Function($$SummaryClaimSourcesTableAnnotationComposer a) f,
  ) {
    final $$SummaryClaimSourcesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.summaryClaimSources,
          getReferencedColumn: (t) => t.claimId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SummaryClaimSourcesTableAnnotationComposer(
                $db: $db,
                $table: $db.summaryClaimSources,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$SummaryClaimsTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $SummaryClaimsTable,
          SummaryClaim,
          $$SummaryClaimsTableFilterComposer,
          $$SummaryClaimsTableOrderingComposer,
          $$SummaryClaimsTableAnnotationComposer,
          $$SummaryClaimsTableCreateCompanionBuilder,
          $$SummaryClaimsTableUpdateCompanionBuilder,
          (SummaryClaim, $$SummaryClaimsTableReferences),
          SummaryClaim,
          PrefetchHooks Function({bool summaryId, bool summaryClaimSourcesRefs})
        > {
  $$SummaryClaimsTableTableManager(
    _$EchoNoteDatabase db,
    $SummaryClaimsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SummaryClaimsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SummaryClaimsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SummaryClaimsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> summaryId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<bool> isUncertain = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummaryClaimsCompanion(
                id: id,
                summaryId: summaryId,
                position: position,
                content: content,
                isUncertain: isUncertain,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String summaryId,
                required int position,
                required String content,
                Value<bool> isUncertain = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummaryClaimsCompanion.insert(
                id: id,
                summaryId: summaryId,
                position: position,
                content: content,
                isUncertain: isUncertain,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SummaryClaimsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({summaryId = false, summaryClaimSourcesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (summaryClaimSourcesRefs) db.summaryClaimSources,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (summaryId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.summaryId,
                                    referencedTable:
                                        $$SummaryClaimsTableReferences
                                            ._summaryIdTable(db),
                                    referencedColumn:
                                        $$SummaryClaimsTableReferences
                                            ._summaryIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (summaryClaimSourcesRefs)
                        await $_getPrefetchedData<
                          SummaryClaim,
                          $SummaryClaimsTable,
                          SummaryClaimSource
                        >(
                          currentTable: table,
                          referencedTable: $$SummaryClaimsTableReferences
                              ._summaryClaimSourcesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SummaryClaimsTableReferences(
                                db,
                                table,
                                p0,
                              ).summaryClaimSourcesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.claimId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SummaryClaimsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $SummaryClaimsTable,
      SummaryClaim,
      $$SummaryClaimsTableFilterComposer,
      $$SummaryClaimsTableOrderingComposer,
      $$SummaryClaimsTableAnnotationComposer,
      $$SummaryClaimsTableCreateCompanionBuilder,
      $$SummaryClaimsTableUpdateCompanionBuilder,
      (SummaryClaim, $$SummaryClaimsTableReferences),
      SummaryClaim,
      PrefetchHooks Function({bool summaryId, bool summaryClaimSourcesRefs})
    >;
typedef $$SummaryClaimSourcesTableCreateCompanionBuilder =
    SummaryClaimSourcesCompanion Function({
      required String claimId,
      required String sentenceId,
      required int position,
      Value<int> rowid,
    });
typedef $$SummaryClaimSourcesTableUpdateCompanionBuilder =
    SummaryClaimSourcesCompanion Function({
      Value<String> claimId,
      Value<String> sentenceId,
      Value<int> position,
      Value<int> rowid,
    });

final class $$SummaryClaimSourcesTableReferences
    extends
        BaseReferences<
          _$EchoNoteDatabase,
          $SummaryClaimSourcesTable,
          SummaryClaimSource
        > {
  $$SummaryClaimSourcesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SummaryClaimsTable _claimIdTable(_$EchoNoteDatabase db) =>
      db.summaryClaims.createAlias(
        $_aliasNameGenerator(
          db.summaryClaimSources.claimId,
          db.summaryClaims.id,
        ),
      );

  $$SummaryClaimsTableProcessedTableManager get claimId {
    final $_column = $_itemColumn<String>('claim_id')!;

    final manager = $$SummaryClaimsTableTableManager(
      $_db,
      $_db.summaryClaims,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_claimIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $SentencesTable _sentenceIdTable(_$EchoNoteDatabase db) =>
      db.sentences.createAlias(
        $_aliasNameGenerator(
          db.summaryClaimSources.sentenceId,
          db.sentences.id,
        ),
      );

  $$SentencesTableProcessedTableManager get sentenceId {
    final $_column = $_itemColumn<String>('sentence_id')!;

    final manager = $$SentencesTableTableManager(
      $_db,
      $_db.sentences,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sentenceIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SummaryClaimSourcesTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $SummaryClaimSourcesTable> {
  $$SummaryClaimSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  $$SummaryClaimsTableFilterComposer get claimId {
    final $$SummaryClaimsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.claimId,
      referencedTable: $db.summaryClaims,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryClaimsTableFilterComposer(
            $db: $db,
            $table: $db.summaryClaims,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SentencesTableFilterComposer get sentenceId {
    final $$SentencesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sentenceId,
      referencedTable: $db.sentences,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SentencesTableFilterComposer(
            $db: $db,
            $table: $db.sentences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryClaimSourcesTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $SummaryClaimSourcesTable> {
  $$SummaryClaimSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  $$SummaryClaimsTableOrderingComposer get claimId {
    final $$SummaryClaimsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.claimId,
      referencedTable: $db.summaryClaims,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryClaimsTableOrderingComposer(
            $db: $db,
            $table: $db.summaryClaims,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SentencesTableOrderingComposer get sentenceId {
    final $$SentencesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sentenceId,
      referencedTable: $db.sentences,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SentencesTableOrderingComposer(
            $db: $db,
            $table: $db.sentences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryClaimSourcesTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $SummaryClaimSourcesTable> {
  $$SummaryClaimSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  $$SummaryClaimsTableAnnotationComposer get claimId {
    final $$SummaryClaimsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.claimId,
      referencedTable: $db.summaryClaims,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummaryClaimsTableAnnotationComposer(
            $db: $db,
            $table: $db.summaryClaims,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SentencesTableAnnotationComposer get sentenceId {
    final $$SentencesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sentenceId,
      referencedTable: $db.sentences,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SentencesTableAnnotationComposer(
            $db: $db,
            $table: $db.sentences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryClaimSourcesTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $SummaryClaimSourcesTable,
          SummaryClaimSource,
          $$SummaryClaimSourcesTableFilterComposer,
          $$SummaryClaimSourcesTableOrderingComposer,
          $$SummaryClaimSourcesTableAnnotationComposer,
          $$SummaryClaimSourcesTableCreateCompanionBuilder,
          $$SummaryClaimSourcesTableUpdateCompanionBuilder,
          (SummaryClaimSource, $$SummaryClaimSourcesTableReferences),
          SummaryClaimSource,
          PrefetchHooks Function({bool claimId, bool sentenceId})
        > {
  $$SummaryClaimSourcesTableTableManager(
    _$EchoNoteDatabase db,
    $SummaryClaimSourcesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SummaryClaimSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SummaryClaimSourcesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SummaryClaimSourcesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> claimId = const Value.absent(),
                Value<String> sentenceId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummaryClaimSourcesCompanion(
                claimId: claimId,
                sentenceId: sentenceId,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String claimId,
                required String sentenceId,
                required int position,
                Value<int> rowid = const Value.absent(),
              }) => SummaryClaimSourcesCompanion.insert(
                claimId: claimId,
                sentenceId: sentenceId,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SummaryClaimSourcesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({claimId = false, sentenceId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (claimId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.claimId,
                                referencedTable:
                                    $$SummaryClaimSourcesTableReferences
                                        ._claimIdTable(db),
                                referencedColumn:
                                    $$SummaryClaimSourcesTableReferences
                                        ._claimIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (sentenceId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.sentenceId,
                                referencedTable:
                                    $$SummaryClaimSourcesTableReferences
                                        ._sentenceIdTable(db),
                                referencedColumn:
                                    $$SummaryClaimSourcesTableReferences
                                        ._sentenceIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SummaryClaimSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $SummaryClaimSourcesTable,
      SummaryClaimSource,
      $$SummaryClaimSourcesTableFilterComposer,
      $$SummaryClaimSourcesTableOrderingComposer,
      $$SummaryClaimSourcesTableAnnotationComposer,
      $$SummaryClaimSourcesTableCreateCompanionBuilder,
      $$SummaryClaimSourcesTableUpdateCompanionBuilder,
      (SummaryClaimSource, $$SummaryClaimSourcesTableReferences),
      SummaryClaimSource,
      PrefetchHooks Function({bool claimId, bool sentenceId})
    >;
typedef $$SummaryRejectionsTableCreateCompanionBuilder =
    SummaryRejectionsCompanion Function({
      required String id,
      required String summaryId,
      required int position,
      required String content,
      required String reason,
      Value<String?> offendingToken,
      Value<int> rowid,
    });
typedef $$SummaryRejectionsTableUpdateCompanionBuilder =
    SummaryRejectionsCompanion Function({
      Value<String> id,
      Value<String> summaryId,
      Value<int> position,
      Value<String> content,
      Value<String> reason,
      Value<String?> offendingToken,
      Value<int> rowid,
    });

final class $$SummaryRejectionsTableReferences
    extends
        BaseReferences<
          _$EchoNoteDatabase,
          $SummaryRejectionsTable,
          SummaryRejection
        > {
  $$SummaryRejectionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SummariesTable _summaryIdTable(_$EchoNoteDatabase db) =>
      db.summaries.createAlias(
        $_aliasNameGenerator(db.summaryRejections.summaryId, db.summaries.id),
      );

  $$SummariesTableProcessedTableManager get summaryId {
    final $_column = $_itemColumn<String>('summary_id')!;

    final manager = $$SummariesTableTableManager(
      $_db,
      $_db.summaries,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_summaryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SummaryRejectionsTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $SummaryRejectionsTable> {
  $$SummaryRejectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get offendingToken => $composableBuilder(
    column: $table.offendingToken,
    builder: (column) => ColumnFilters(column),
  );

  $$SummariesTableFilterComposer get summaryId {
    final $$SummariesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableFilterComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryRejectionsTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $SummaryRejectionsTable> {
  $$SummaryRejectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get offendingToken => $composableBuilder(
    column: $table.offendingToken,
    builder: (column) => ColumnOrderings(column),
  );

  $$SummariesTableOrderingComposer get summaryId {
    final $$SummariesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableOrderingComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryRejectionsTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $SummaryRejectionsTable> {
  $$SummaryRejectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get offendingToken => $composableBuilder(
    column: $table.offendingToken,
    builder: (column) => column,
  );

  $$SummariesTableAnnotationComposer get summaryId {
    final $$SummariesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableAnnotationComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryRejectionsTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $SummaryRejectionsTable,
          SummaryRejection,
          $$SummaryRejectionsTableFilterComposer,
          $$SummaryRejectionsTableOrderingComposer,
          $$SummaryRejectionsTableAnnotationComposer,
          $$SummaryRejectionsTableCreateCompanionBuilder,
          $$SummaryRejectionsTableUpdateCompanionBuilder,
          (SummaryRejection, $$SummaryRejectionsTableReferences),
          SummaryRejection,
          PrefetchHooks Function({bool summaryId})
        > {
  $$SummaryRejectionsTableTableManager(
    _$EchoNoteDatabase db,
    $SummaryRejectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SummaryRejectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SummaryRejectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SummaryRejectionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> summaryId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<String?> offendingToken = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummaryRejectionsCompanion(
                id: id,
                summaryId: summaryId,
                position: position,
                content: content,
                reason: reason,
                offendingToken: offendingToken,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String summaryId,
                required int position,
                required String content,
                required String reason,
                Value<String?> offendingToken = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummaryRejectionsCompanion.insert(
                id: id,
                summaryId: summaryId,
                position: position,
                content: content,
                reason: reason,
                offendingToken: offendingToken,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SummaryRejectionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({summaryId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (summaryId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.summaryId,
                                referencedTable:
                                    $$SummaryRejectionsTableReferences
                                        ._summaryIdTable(db),
                                referencedColumn:
                                    $$SummaryRejectionsTableReferences
                                        ._summaryIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SummaryRejectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $SummaryRejectionsTable,
      SummaryRejection,
      $$SummaryRejectionsTableFilterComposer,
      $$SummaryRejectionsTableOrderingComposer,
      $$SummaryRejectionsTableAnnotationComposer,
      $$SummaryRejectionsTableCreateCompanionBuilder,
      $$SummaryRejectionsTableUpdateCompanionBuilder,
      (SummaryRejection, $$SummaryRejectionsTableReferences),
      SummaryRejection,
      PrefetchHooks Function({bool summaryId})
    >;
typedef $$SummaryGapsTableCreateCompanionBuilder =
    SummaryGapsCompanion Function({
      required String id,
      required String summaryId,
      required int firstSentenceNumber,
      required int lastSentenceNumber,
      required String reason,
      Value<int> rowid,
    });
typedef $$SummaryGapsTableUpdateCompanionBuilder =
    SummaryGapsCompanion Function({
      Value<String> id,
      Value<String> summaryId,
      Value<int> firstSentenceNumber,
      Value<int> lastSentenceNumber,
      Value<String> reason,
      Value<int> rowid,
    });

final class $$SummaryGapsTableReferences
    extends BaseReferences<_$EchoNoteDatabase, $SummaryGapsTable, SummaryGap> {
  $$SummaryGapsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SummariesTable _summaryIdTable(_$EchoNoteDatabase db) =>
      db.summaries.createAlias(
        $_aliasNameGenerator(db.summaryGaps.summaryId, db.summaries.id),
      );

  $$SummariesTableProcessedTableManager get summaryId {
    final $_column = $_itemColumn<String>('summary_id')!;

    final manager = $$SummariesTableTableManager(
      $_db,
      $_db.summaries,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_summaryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SummaryGapsTableFilterComposer
    extends Composer<_$EchoNoteDatabase, $SummaryGapsTable> {
  $$SummaryGapsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get firstSentenceNumber => $composableBuilder(
    column: $table.firstSentenceNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSentenceNumber => $composableBuilder(
    column: $table.lastSentenceNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  $$SummariesTableFilterComposer get summaryId {
    final $$SummariesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableFilterComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryGapsTableOrderingComposer
    extends Composer<_$EchoNoteDatabase, $SummaryGapsTable> {
  $$SummaryGapsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get firstSentenceNumber => $composableBuilder(
    column: $table.firstSentenceNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSentenceNumber => $composableBuilder(
    column: $table.lastSentenceNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  $$SummariesTableOrderingComposer get summaryId {
    final $$SummariesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableOrderingComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryGapsTableAnnotationComposer
    extends Composer<_$EchoNoteDatabase, $SummaryGapsTable> {
  $$SummaryGapsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get firstSentenceNumber => $composableBuilder(
    column: $table.firstSentenceNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSentenceNumber => $composableBuilder(
    column: $table.lastSentenceNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  $$SummariesTableAnnotationComposer get summaryId {
    final $$SummariesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.summaryId,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableAnnotationComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummaryGapsTableTableManager
    extends
        RootTableManager<
          _$EchoNoteDatabase,
          $SummaryGapsTable,
          SummaryGap,
          $$SummaryGapsTableFilterComposer,
          $$SummaryGapsTableOrderingComposer,
          $$SummaryGapsTableAnnotationComposer,
          $$SummaryGapsTableCreateCompanionBuilder,
          $$SummaryGapsTableUpdateCompanionBuilder,
          (SummaryGap, $$SummaryGapsTableReferences),
          SummaryGap,
          PrefetchHooks Function({bool summaryId})
        > {
  $$SummaryGapsTableTableManager(_$EchoNoteDatabase db, $SummaryGapsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SummaryGapsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SummaryGapsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SummaryGapsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> summaryId = const Value.absent(),
                Value<int> firstSentenceNumber = const Value.absent(),
                Value<int> lastSentenceNumber = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummaryGapsCompanion(
                id: id,
                summaryId: summaryId,
                firstSentenceNumber: firstSentenceNumber,
                lastSentenceNumber: lastSentenceNumber,
                reason: reason,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String summaryId,
                required int firstSentenceNumber,
                required int lastSentenceNumber,
                required String reason,
                Value<int> rowid = const Value.absent(),
              }) => SummaryGapsCompanion.insert(
                id: id,
                summaryId: summaryId,
                firstSentenceNumber: firstSentenceNumber,
                lastSentenceNumber: lastSentenceNumber,
                reason: reason,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SummaryGapsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({summaryId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (summaryId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.summaryId,
                                referencedTable: $$SummaryGapsTableReferences
                                    ._summaryIdTable(db),
                                referencedColumn: $$SummaryGapsTableReferences
                                    ._summaryIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SummaryGapsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoNoteDatabase,
      $SummaryGapsTable,
      SummaryGap,
      $$SummaryGapsTableFilterComposer,
      $$SummaryGapsTableOrderingComposer,
      $$SummaryGapsTableAnnotationComposer,
      $$SummaryGapsTableCreateCompanionBuilder,
      $$SummaryGapsTableUpdateCompanionBuilder,
      (SummaryGap, $$SummaryGapsTableReferences),
      SummaryGap,
      PrefetchHooks Function({bool summaryId})
    >;

class $EchoNoteDatabaseManager {
  final _$EchoNoteDatabase _db;
  $EchoNoteDatabaseManager(this._db);
  $$ProjectsTableTableManager get projects =>
      $$ProjectsTableTableManager(_db, _db.projects);
  $$RecordingsTableTableManager get recordings =>
      $$RecordingsTableTableManager(_db, _db.recordings);
  $$SegmentsTableTableManager get segments =>
      $$SegmentsTableTableManager(_db, _db.segments);
  $$SentencesTableTableManager get sentences =>
      $$SentencesTableTableManager(_db, _db.sentences);
  $$SummariesTableTableManager get summaries =>
      $$SummariesTableTableManager(_db, _db.summaries);
  $$SummaryClaimsTableTableManager get summaryClaims =>
      $$SummaryClaimsTableTableManager(_db, _db.summaryClaims);
  $$SummaryClaimSourcesTableTableManager get summaryClaimSources =>
      $$SummaryClaimSourcesTableTableManager(_db, _db.summaryClaimSources);
  $$SummaryRejectionsTableTableManager get summaryRejections =>
      $$SummaryRejectionsTableTableManager(_db, _db.summaryRejections);
  $$SummaryGapsTableTableManager get summaryGaps =>
      $$SummaryGapsTableTableManager(_db, _db.summaryGaps);
}
