// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $SettingsTableTable extends SettingsTable
    with TableInfo<$SettingsTableTable, SettingsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingsRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTableTable createAlias(String alias) {
    return $SettingsTableTable(attachedDatabase, alias);
  }
}

class SettingsRow extends DataClass implements Insertable<SettingsRow> {
  final String key;
  final String value;
  const SettingsRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsTableCompanion toCompanion(bool nullToAbsent) {
    return SettingsTableCompanion(key: Value(key), value: Value(value));
  }

  factory SettingsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingsRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingsRow copyWith({String? key, String? value}) =>
      SettingsRow(key: key ?? this.key, value: value ?? this.value);
  SettingsRow copyWithCompanion(SettingsTableCompanion data) {
    return SettingsRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingsRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingsRow &&
          other.key == this.key &&
          other.value == this.value);
}

class SettingsTableCompanion extends UpdateCompanion<SettingsRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsTableCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsTableCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingsRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsTableCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsTableCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsTableCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTableTable extends CategoriesTable
    with TableInfo<$CategoriesTableTable, CategoriesRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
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
  @override
  List<GeneratedColumn> get $columns => [id, name];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoriesRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoriesRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoriesRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
    );
  }

  @override
  $CategoriesTableTable createAlias(String alias) {
    return $CategoriesTableTable(attachedDatabase, alias);
  }
}

class CategoriesRow extends DataClass implements Insertable<CategoriesRow> {
  final int id;
  final String name;
  const CategoriesRow({required this.id, required this.name});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    return map;
  }

  CategoriesTableCompanion toCompanion(bool nullToAbsent) {
    return CategoriesTableCompanion(id: Value(id), name: Value(name));
  }

  factory CategoriesRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoriesRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
    };
  }

  CategoriesRow copyWith({int? id, String? name}) =>
      CategoriesRow(id: id ?? this.id, name: name ?? this.name);
  CategoriesRow copyWithCompanion(CategoriesTableCompanion data) {
    return CategoriesRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesRow(')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoriesRow &&
          other.id == this.id &&
          other.name == this.name);
}

class CategoriesTableCompanion extends UpdateCompanion<CategoriesRow> {
  final Value<int> id;
  final Value<String> name;
  const CategoriesTableCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
  });
  CategoriesTableCompanion.insert({
    this.id = const Value.absent(),
    required String name,
  }) : name = Value(name);
  static Insertable<CategoriesRow> custom({
    Expression<int>? id,
    Expression<String>? name,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
    });
  }

  CategoriesTableCompanion copyWith({Value<int>? id, Value<String>? name}) {
    return CategoriesTableCompanion(id: id ?? this.id, name: name ?? this.name);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesTableCompanion(')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }
}

class $PdfsTableTable extends PdfsTable
    with TableInfo<$PdfsTableTable, PdfsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PdfsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pathKeyMeta = const VerificationMeta(
    'pathKey',
  );
  @override
  late final GeneratedColumn<String> pathKey = GeneratedColumn<String>(
    'path_key',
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
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<int> categoryId = GeneratedColumn<int>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id) ON DELETE SET NULL',
    ),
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
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mtimeMeta = const VerificationMeta('mtime');
  @override
  late final GeneratedColumn<double> mtime = GeneratedColumn<double>(
    'mtime',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _qCountMeta = const VerificationMeta('qCount');
  @override
  late final GeneratedColumn<int> qCount = GeneratedColumn<int>(
    'q_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<String> addedAt = GeneratedColumn<String>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastOpenedMeta = const VerificationMeta(
    'lastOpened',
  );
  @override
  late final GeneratedColumn<String> lastOpened = GeneratedColumn<String>(
    'last_opened',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _removedMeta = const VerificationMeta(
    'removed',
  );
  @override
  late final GeneratedColumn<int> removed = GeneratedColumn<int>(
    'removed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    path,
    pathKey,
    name,
    categoryId,
    sha256,
    size,
    mtime,
    qCount,
    addedAt,
    lastOpened,
    removed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pdfs';
  @override
  VerificationContext validateIntegrity(
    Insertable<PdfsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('path_key')) {
      context.handle(
        _pathKeyMeta,
        pathKey.isAcceptableOrUnknown(data['path_key']!, _pathKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_pathKeyMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('mtime')) {
      context.handle(
        _mtimeMeta,
        mtime.isAcceptableOrUnknown(data['mtime']!, _mtimeMeta),
      );
    }
    if (data.containsKey('q_count')) {
      context.handle(
        _qCountMeta,
        qCount.isAcceptableOrUnknown(data['q_count']!, _qCountMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('last_opened')) {
      context.handle(
        _lastOpenedMeta,
        lastOpened.isAcceptableOrUnknown(data['last_opened']!, _lastOpenedMeta),
      );
    }
    if (data.containsKey('removed')) {
      context.handle(
        _removedMeta,
        removed.isAcceptableOrUnknown(data['removed']!, _removedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PdfsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PdfsRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      pathKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path_key'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}category_id'],
      ),
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      ),
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      ),
      mtime: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}mtime'],
      ),
      qCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}q_count'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}added_at'],
      )!,
      lastOpened: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_opened'],
      ),
      removed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}removed'],
      )!,
    );
  }

  @override
  $PdfsTableTable createAlias(String alias) {
    return $PdfsTableTable(attachedDatabase, alias);
  }
}

class PdfsRow extends DataClass implements Insertable<PdfsRow> {
  final int id;
  final String path;
  final String pathKey;
  final String name;
  final int? categoryId;
  final String? sha256;
  final int? size;
  final double? mtime;
  final int qCount;
  final String addedAt;
  final String? lastOpened;
  final int removed;
  const PdfsRow({
    required this.id,
    required this.path,
    required this.pathKey,
    required this.name,
    this.categoryId,
    this.sha256,
    this.size,
    this.mtime,
    required this.qCount,
    required this.addedAt,
    this.lastOpened,
    required this.removed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['path'] = Variable<String>(path);
    map['path_key'] = Variable<String>(pathKey);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<int>(categoryId);
    }
    if (!nullToAbsent || sha256 != null) {
      map['sha256'] = Variable<String>(sha256);
    }
    if (!nullToAbsent || size != null) {
      map['size'] = Variable<int>(size);
    }
    if (!nullToAbsent || mtime != null) {
      map['mtime'] = Variable<double>(mtime);
    }
    map['q_count'] = Variable<int>(qCount);
    map['added_at'] = Variable<String>(addedAt);
    if (!nullToAbsent || lastOpened != null) {
      map['last_opened'] = Variable<String>(lastOpened);
    }
    map['removed'] = Variable<int>(removed);
    return map;
  }

  PdfsTableCompanion toCompanion(bool nullToAbsent) {
    return PdfsTableCompanion(
      id: Value(id),
      path: Value(path),
      pathKey: Value(pathKey),
      name: Value(name),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      sha256: sha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(sha256),
      size: size == null && nullToAbsent ? const Value.absent() : Value(size),
      mtime: mtime == null && nullToAbsent
          ? const Value.absent()
          : Value(mtime),
      qCount: Value(qCount),
      addedAt: Value(addedAt),
      lastOpened: lastOpened == null && nullToAbsent
          ? const Value.absent()
          : Value(lastOpened),
      removed: Value(removed),
    );
  }

  factory PdfsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PdfsRow(
      id: serializer.fromJson<int>(json['id']),
      path: serializer.fromJson<String>(json['path']),
      pathKey: serializer.fromJson<String>(json['pathKey']),
      name: serializer.fromJson<String>(json['name']),
      categoryId: serializer.fromJson<int?>(json['categoryId']),
      sha256: serializer.fromJson<String?>(json['sha256']),
      size: serializer.fromJson<int?>(json['size']),
      mtime: serializer.fromJson<double?>(json['mtime']),
      qCount: serializer.fromJson<int>(json['qCount']),
      addedAt: serializer.fromJson<String>(json['addedAt']),
      lastOpened: serializer.fromJson<String?>(json['lastOpened']),
      removed: serializer.fromJson<int>(json['removed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'path': serializer.toJson<String>(path),
      'pathKey': serializer.toJson<String>(pathKey),
      'name': serializer.toJson<String>(name),
      'categoryId': serializer.toJson<int?>(categoryId),
      'sha256': serializer.toJson<String?>(sha256),
      'size': serializer.toJson<int?>(size),
      'mtime': serializer.toJson<double?>(mtime),
      'qCount': serializer.toJson<int>(qCount),
      'addedAt': serializer.toJson<String>(addedAt),
      'lastOpened': serializer.toJson<String?>(lastOpened),
      'removed': serializer.toJson<int>(removed),
    };
  }

  PdfsRow copyWith({
    int? id,
    String? path,
    String? pathKey,
    String? name,
    Value<int?> categoryId = const Value.absent(),
    Value<String?> sha256 = const Value.absent(),
    Value<int?> size = const Value.absent(),
    Value<double?> mtime = const Value.absent(),
    int? qCount,
    String? addedAt,
    Value<String?> lastOpened = const Value.absent(),
    int? removed,
  }) => PdfsRow(
    id: id ?? this.id,
    path: path ?? this.path,
    pathKey: pathKey ?? this.pathKey,
    name: name ?? this.name,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    sha256: sha256.present ? sha256.value : this.sha256,
    size: size.present ? size.value : this.size,
    mtime: mtime.present ? mtime.value : this.mtime,
    qCount: qCount ?? this.qCount,
    addedAt: addedAt ?? this.addedAt,
    lastOpened: lastOpened.present ? lastOpened.value : this.lastOpened,
    removed: removed ?? this.removed,
  );
  PdfsRow copyWithCompanion(PdfsTableCompanion data) {
    return PdfsRow(
      id: data.id.present ? data.id.value : this.id,
      path: data.path.present ? data.path.value : this.path,
      pathKey: data.pathKey.present ? data.pathKey.value : this.pathKey,
      name: data.name.present ? data.name.value : this.name,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      size: data.size.present ? data.size.value : this.size,
      mtime: data.mtime.present ? data.mtime.value : this.mtime,
      qCount: data.qCount.present ? data.qCount.value : this.qCount,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      lastOpened: data.lastOpened.present
          ? data.lastOpened.value
          : this.lastOpened,
      removed: data.removed.present ? data.removed.value : this.removed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PdfsRow(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('pathKey: $pathKey, ')
          ..write('name: $name, ')
          ..write('categoryId: $categoryId, ')
          ..write('sha256: $sha256, ')
          ..write('size: $size, ')
          ..write('mtime: $mtime, ')
          ..write('qCount: $qCount, ')
          ..write('addedAt: $addedAt, ')
          ..write('lastOpened: $lastOpened, ')
          ..write('removed: $removed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    path,
    pathKey,
    name,
    categoryId,
    sha256,
    size,
    mtime,
    qCount,
    addedAt,
    lastOpened,
    removed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PdfsRow &&
          other.id == this.id &&
          other.path == this.path &&
          other.pathKey == this.pathKey &&
          other.name == this.name &&
          other.categoryId == this.categoryId &&
          other.sha256 == this.sha256 &&
          other.size == this.size &&
          other.mtime == this.mtime &&
          other.qCount == this.qCount &&
          other.addedAt == this.addedAt &&
          other.lastOpened == this.lastOpened &&
          other.removed == this.removed);
}

class PdfsTableCompanion extends UpdateCompanion<PdfsRow> {
  final Value<int> id;
  final Value<String> path;
  final Value<String> pathKey;
  final Value<String> name;
  final Value<int?> categoryId;
  final Value<String?> sha256;
  final Value<int?> size;
  final Value<double?> mtime;
  final Value<int> qCount;
  final Value<String> addedAt;
  final Value<String?> lastOpened;
  final Value<int> removed;
  const PdfsTableCompanion({
    this.id = const Value.absent(),
    this.path = const Value.absent(),
    this.pathKey = const Value.absent(),
    this.name = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.size = const Value.absent(),
    this.mtime = const Value.absent(),
    this.qCount = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.lastOpened = const Value.absent(),
    this.removed = const Value.absent(),
  });
  PdfsTableCompanion.insert({
    this.id = const Value.absent(),
    required String path,
    required String pathKey,
    required String name,
    this.categoryId = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.size = const Value.absent(),
    this.mtime = const Value.absent(),
    this.qCount = const Value.absent(),
    required String addedAt,
    this.lastOpened = const Value.absent(),
    this.removed = const Value.absent(),
  }) : path = Value(path),
       pathKey = Value(pathKey),
       name = Value(name),
       addedAt = Value(addedAt);
  static Insertable<PdfsRow> custom({
    Expression<int>? id,
    Expression<String>? path,
    Expression<String>? pathKey,
    Expression<String>? name,
    Expression<int>? categoryId,
    Expression<String>? sha256,
    Expression<int>? size,
    Expression<double>? mtime,
    Expression<int>? qCount,
    Expression<String>? addedAt,
    Expression<String>? lastOpened,
    Expression<int>? removed,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (path != null) 'path': path,
      if (pathKey != null) 'path_key': pathKey,
      if (name != null) 'name': name,
      if (categoryId != null) 'category_id': categoryId,
      if (sha256 != null) 'sha256': sha256,
      if (size != null) 'size': size,
      if (mtime != null) 'mtime': mtime,
      if (qCount != null) 'q_count': qCount,
      if (addedAt != null) 'added_at': addedAt,
      if (lastOpened != null) 'last_opened': lastOpened,
      if (removed != null) 'removed': removed,
    });
  }

  PdfsTableCompanion copyWith({
    Value<int>? id,
    Value<String>? path,
    Value<String>? pathKey,
    Value<String>? name,
    Value<int?>? categoryId,
    Value<String?>? sha256,
    Value<int?>? size,
    Value<double?>? mtime,
    Value<int>? qCount,
    Value<String>? addedAt,
    Value<String?>? lastOpened,
    Value<int>? removed,
  }) {
    return PdfsTableCompanion(
      id: id ?? this.id,
      path: path ?? this.path,
      pathKey: pathKey ?? this.pathKey,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      sha256: sha256 ?? this.sha256,
      size: size ?? this.size,
      mtime: mtime ?? this.mtime,
      qCount: qCount ?? this.qCount,
      addedAt: addedAt ?? this.addedAt,
      lastOpened: lastOpened ?? this.lastOpened,
      removed: removed ?? this.removed,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (pathKey.present) {
      map['path_key'] = Variable<String>(pathKey.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<int>(categoryId.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (mtime.present) {
      map['mtime'] = Variable<double>(mtime.value);
    }
    if (qCount.present) {
      map['q_count'] = Variable<int>(qCount.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<String>(addedAt.value);
    }
    if (lastOpened.present) {
      map['last_opened'] = Variable<String>(lastOpened.value);
    }
    if (removed.present) {
      map['removed'] = Variable<int>(removed.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PdfsTableCompanion(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('pathKey: $pathKey, ')
          ..write('name: $name, ')
          ..write('categoryId: $categoryId, ')
          ..write('sha256: $sha256, ')
          ..write('size: $size, ')
          ..write('mtime: $mtime, ')
          ..write('qCount: $qCount, ')
          ..write('addedAt: $addedAt, ')
          ..write('lastOpened: $lastOpened, ')
          ..write('removed: $removed')
          ..write(')'))
        .toString();
  }
}

class $QstateTableTable extends QstateTable
    with TableInfo<$QstateTableTable, QstateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QstateTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _pdfIdMeta = const VerificationMeta('pdfId');
  @override
  late final GeneratedColumn<int> pdfId = GeneratedColumn<int>(
    'pdf_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pdfs (id)',
    ),
  );
  static const VerificationMeta _fpMeta = const VerificationMeta('fp');
  @override
  late final GeneratedColumn<String> fp = GeneratedColumn<String>(
    'fp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qnumMeta = const VerificationMeta('qnum');
  @override
  late final GeneratedColumn<int> qnum = GeneratedColumn<int>(
    'qnum',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastQnumMeta = const VerificationMeta(
    'lastQnum',
  );
  @override
  late final GeneratedColumn<int> lastQnum = GeneratedColumn<int>(
    'last_qnum',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _favoriteMeta = const VerificationMeta(
    'favorite',
  );
  @override
  late final GeneratedColumn<int> favorite = GeneratedColumn<int>(
    'favorite',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _difficultMeta = const VerificationMeta(
    'difficult',
  );
  @override
  late final GeneratedColumn<int> difficult = GeneratedColumn<int>(
    'difficult',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _markedMeta = const VerificationMeta('marked');
  @override
  late final GeneratedColumn<int> marked = GeneratedColumn<int>(
    'marked',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _timesWrongMeta = const VerificationMeta(
    'timesWrong',
  );
  @override
  late final GeneratedColumn<int> timesWrong = GeneratedColumn<int>(
    'times_wrong',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _timesCorrectMeta = const VerificationMeta(
    'timesCorrect',
  );
  @override
  late final GeneratedColumn<int> timesCorrect = GeneratedColumn<int>(
    'times_correct',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _timesSkippedMeta = const VerificationMeta(
    'timesSkipped',
  );
  @override
  late final GeneratedColumn<int> timesSkipped = GeneratedColumn<int>(
    'times_skipped',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _inMistakesMeta = const VerificationMeta(
    'inMistakes',
  );
  @override
  late final GeneratedColumn<int> inMistakes = GeneratedColumn<int>(
    'in_mistakes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _inSkippedMeta = const VerificationMeta(
    'inSkipped',
  );
  @override
  late final GeneratedColumn<int> inSkipped = GeneratedColumn<int>(
    'in_skipped',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastResultMeta = const VerificationMeta(
    'lastResult',
  );
  @override
  late final GeneratedColumn<String> lastResult = GeneratedColumn<String>(
    'last_result',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSeenMeta = const VerificationMeta(
    'lastSeen',
  );
  @override
  late final GeneratedColumn<String> lastSeen = GeneratedColumn<String>(
    'last_seen',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastWrongMeta = const VerificationMeta(
    'lastWrong',
  );
  @override
  late final GeneratedColumn<String> lastWrong = GeneratedColumn<String>(
    'last_wrong',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _staleMeta = const VerificationMeta('stale');
  @override
  late final GeneratedColumn<int> stale = GeneratedColumn<int>(
    'stale',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pdfId,
    fp,
    qnum,
    lastQnum,
    favorite,
    difficult,
    marked,
    note,
    timesWrong,
    timesCorrect,
    timesSkipped,
    inMistakes,
    inSkipped,
    lastResult,
    lastSeen,
    lastWrong,
    stale,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'qstate';
  @override
  VerificationContext validateIntegrity(
    Insertable<QstateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pdf_id')) {
      context.handle(
        _pdfIdMeta,
        pdfId.isAcceptableOrUnknown(data['pdf_id']!, _pdfIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pdfIdMeta);
    }
    if (data.containsKey('fp')) {
      context.handle(_fpMeta, fp.isAcceptableOrUnknown(data['fp']!, _fpMeta));
    } else if (isInserting) {
      context.missing(_fpMeta);
    }
    if (data.containsKey('qnum')) {
      context.handle(
        _qnumMeta,
        qnum.isAcceptableOrUnknown(data['qnum']!, _qnumMeta),
      );
    }
    if (data.containsKey('last_qnum')) {
      context.handle(
        _lastQnumMeta,
        lastQnum.isAcceptableOrUnknown(data['last_qnum']!, _lastQnumMeta),
      );
    }
    if (data.containsKey('favorite')) {
      context.handle(
        _favoriteMeta,
        favorite.isAcceptableOrUnknown(data['favorite']!, _favoriteMeta),
      );
    }
    if (data.containsKey('difficult')) {
      context.handle(
        _difficultMeta,
        difficult.isAcceptableOrUnknown(data['difficult']!, _difficultMeta),
      );
    }
    if (data.containsKey('marked')) {
      context.handle(
        _markedMeta,
        marked.isAcceptableOrUnknown(data['marked']!, _markedMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('times_wrong')) {
      context.handle(
        _timesWrongMeta,
        timesWrong.isAcceptableOrUnknown(data['times_wrong']!, _timesWrongMeta),
      );
    }
    if (data.containsKey('times_correct')) {
      context.handle(
        _timesCorrectMeta,
        timesCorrect.isAcceptableOrUnknown(
          data['times_correct']!,
          _timesCorrectMeta,
        ),
      );
    }
    if (data.containsKey('times_skipped')) {
      context.handle(
        _timesSkippedMeta,
        timesSkipped.isAcceptableOrUnknown(
          data['times_skipped']!,
          _timesSkippedMeta,
        ),
      );
    }
    if (data.containsKey('in_mistakes')) {
      context.handle(
        _inMistakesMeta,
        inMistakes.isAcceptableOrUnknown(data['in_mistakes']!, _inMistakesMeta),
      );
    }
    if (data.containsKey('in_skipped')) {
      context.handle(
        _inSkippedMeta,
        inSkipped.isAcceptableOrUnknown(data['in_skipped']!, _inSkippedMeta),
      );
    }
    if (data.containsKey('last_result')) {
      context.handle(
        _lastResultMeta,
        lastResult.isAcceptableOrUnknown(data['last_result']!, _lastResultMeta),
      );
    }
    if (data.containsKey('last_seen')) {
      context.handle(
        _lastSeenMeta,
        lastSeen.isAcceptableOrUnknown(data['last_seen']!, _lastSeenMeta),
      );
    }
    if (data.containsKey('last_wrong')) {
      context.handle(
        _lastWrongMeta,
        lastWrong.isAcceptableOrUnknown(data['last_wrong']!, _lastWrongMeta),
      );
    }
    if (data.containsKey('stale')) {
      context.handle(
        _staleMeta,
        stale.isAcceptableOrUnknown(data['stale']!, _staleMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  QstateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QstateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      pdfId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pdf_id'],
      )!,
      fp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fp'],
      )!,
      qnum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}qnum'],
      ),
      lastQnum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_qnum'],
      ),
      favorite: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}favorite'],
      )!,
      difficult: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}difficult'],
      )!,
      marked: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}marked'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      timesWrong: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}times_wrong'],
      )!,
      timesCorrect: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}times_correct'],
      )!,
      timesSkipped: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}times_skipped'],
      )!,
      inMistakes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}in_mistakes'],
      )!,
      inSkipped: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}in_skipped'],
      )!,
      lastResult: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_result'],
      ),
      lastSeen: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_seen'],
      ),
      lastWrong: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_wrong'],
      ),
      stale: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stale'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      ),
    );
  }

  @override
  $QstateTableTable createAlias(String alias) {
    return $QstateTableTable(attachedDatabase, alias);
  }
}

class QstateRow extends DataClass implements Insertable<QstateRow> {
  final int id;
  final int pdfId;
  final String fp;
  final int? qnum;
  final int? lastQnum;
  final int favorite;
  final int difficult;
  final int marked;
  final String note;
  final int timesWrong;
  final int timesCorrect;
  final int timesSkipped;
  final int inMistakes;
  final int inSkipped;
  final String? lastResult;
  final String? lastSeen;
  final String? lastWrong;
  final int stale;
  final String? updatedAt;
  const QstateRow({
    required this.id,
    required this.pdfId,
    required this.fp,
    this.qnum,
    this.lastQnum,
    required this.favorite,
    required this.difficult,
    required this.marked,
    required this.note,
    required this.timesWrong,
    required this.timesCorrect,
    required this.timesSkipped,
    required this.inMistakes,
    required this.inSkipped,
    this.lastResult,
    this.lastSeen,
    this.lastWrong,
    required this.stale,
    this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['pdf_id'] = Variable<int>(pdfId);
    map['fp'] = Variable<String>(fp);
    if (!nullToAbsent || qnum != null) {
      map['qnum'] = Variable<int>(qnum);
    }
    if (!nullToAbsent || lastQnum != null) {
      map['last_qnum'] = Variable<int>(lastQnum);
    }
    map['favorite'] = Variable<int>(favorite);
    map['difficult'] = Variable<int>(difficult);
    map['marked'] = Variable<int>(marked);
    map['note'] = Variable<String>(note);
    map['times_wrong'] = Variable<int>(timesWrong);
    map['times_correct'] = Variable<int>(timesCorrect);
    map['times_skipped'] = Variable<int>(timesSkipped);
    map['in_mistakes'] = Variable<int>(inMistakes);
    map['in_skipped'] = Variable<int>(inSkipped);
    if (!nullToAbsent || lastResult != null) {
      map['last_result'] = Variable<String>(lastResult);
    }
    if (!nullToAbsent || lastSeen != null) {
      map['last_seen'] = Variable<String>(lastSeen);
    }
    if (!nullToAbsent || lastWrong != null) {
      map['last_wrong'] = Variable<String>(lastWrong);
    }
    map['stale'] = Variable<int>(stale);
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<String>(updatedAt);
    }
    return map;
  }

  QstateTableCompanion toCompanion(bool nullToAbsent) {
    return QstateTableCompanion(
      id: Value(id),
      pdfId: Value(pdfId),
      fp: Value(fp),
      qnum: qnum == null && nullToAbsent ? const Value.absent() : Value(qnum),
      lastQnum: lastQnum == null && nullToAbsent
          ? const Value.absent()
          : Value(lastQnum),
      favorite: Value(favorite),
      difficult: Value(difficult),
      marked: Value(marked),
      note: Value(note),
      timesWrong: Value(timesWrong),
      timesCorrect: Value(timesCorrect),
      timesSkipped: Value(timesSkipped),
      inMistakes: Value(inMistakes),
      inSkipped: Value(inSkipped),
      lastResult: lastResult == null && nullToAbsent
          ? const Value.absent()
          : Value(lastResult),
      lastSeen: lastSeen == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSeen),
      lastWrong: lastWrong == null && nullToAbsent
          ? const Value.absent()
          : Value(lastWrong),
      stale: Value(stale),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
    );
  }

  factory QstateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QstateRow(
      id: serializer.fromJson<int>(json['id']),
      pdfId: serializer.fromJson<int>(json['pdfId']),
      fp: serializer.fromJson<String>(json['fp']),
      qnum: serializer.fromJson<int?>(json['qnum']),
      lastQnum: serializer.fromJson<int?>(json['lastQnum']),
      favorite: serializer.fromJson<int>(json['favorite']),
      difficult: serializer.fromJson<int>(json['difficult']),
      marked: serializer.fromJson<int>(json['marked']),
      note: serializer.fromJson<String>(json['note']),
      timesWrong: serializer.fromJson<int>(json['timesWrong']),
      timesCorrect: serializer.fromJson<int>(json['timesCorrect']),
      timesSkipped: serializer.fromJson<int>(json['timesSkipped']),
      inMistakes: serializer.fromJson<int>(json['inMistakes']),
      inSkipped: serializer.fromJson<int>(json['inSkipped']),
      lastResult: serializer.fromJson<String?>(json['lastResult']),
      lastSeen: serializer.fromJson<String?>(json['lastSeen']),
      lastWrong: serializer.fromJson<String?>(json['lastWrong']),
      stale: serializer.fromJson<int>(json['stale']),
      updatedAt: serializer.fromJson<String?>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'pdfId': serializer.toJson<int>(pdfId),
      'fp': serializer.toJson<String>(fp),
      'qnum': serializer.toJson<int?>(qnum),
      'lastQnum': serializer.toJson<int?>(lastQnum),
      'favorite': serializer.toJson<int>(favorite),
      'difficult': serializer.toJson<int>(difficult),
      'marked': serializer.toJson<int>(marked),
      'note': serializer.toJson<String>(note),
      'timesWrong': serializer.toJson<int>(timesWrong),
      'timesCorrect': serializer.toJson<int>(timesCorrect),
      'timesSkipped': serializer.toJson<int>(timesSkipped),
      'inMistakes': serializer.toJson<int>(inMistakes),
      'inSkipped': serializer.toJson<int>(inSkipped),
      'lastResult': serializer.toJson<String?>(lastResult),
      'lastSeen': serializer.toJson<String?>(lastSeen),
      'lastWrong': serializer.toJson<String?>(lastWrong),
      'stale': serializer.toJson<int>(stale),
      'updatedAt': serializer.toJson<String?>(updatedAt),
    };
  }

  QstateRow copyWith({
    int? id,
    int? pdfId,
    String? fp,
    Value<int?> qnum = const Value.absent(),
    Value<int?> lastQnum = const Value.absent(),
    int? favorite,
    int? difficult,
    int? marked,
    String? note,
    int? timesWrong,
    int? timesCorrect,
    int? timesSkipped,
    int? inMistakes,
    int? inSkipped,
    Value<String?> lastResult = const Value.absent(),
    Value<String?> lastSeen = const Value.absent(),
    Value<String?> lastWrong = const Value.absent(),
    int? stale,
    Value<String?> updatedAt = const Value.absent(),
  }) => QstateRow(
    id: id ?? this.id,
    pdfId: pdfId ?? this.pdfId,
    fp: fp ?? this.fp,
    qnum: qnum.present ? qnum.value : this.qnum,
    lastQnum: lastQnum.present ? lastQnum.value : this.lastQnum,
    favorite: favorite ?? this.favorite,
    difficult: difficult ?? this.difficult,
    marked: marked ?? this.marked,
    note: note ?? this.note,
    timesWrong: timesWrong ?? this.timesWrong,
    timesCorrect: timesCorrect ?? this.timesCorrect,
    timesSkipped: timesSkipped ?? this.timesSkipped,
    inMistakes: inMistakes ?? this.inMistakes,
    inSkipped: inSkipped ?? this.inSkipped,
    lastResult: lastResult.present ? lastResult.value : this.lastResult,
    lastSeen: lastSeen.present ? lastSeen.value : this.lastSeen,
    lastWrong: lastWrong.present ? lastWrong.value : this.lastWrong,
    stale: stale ?? this.stale,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
  );
  QstateRow copyWithCompanion(QstateTableCompanion data) {
    return QstateRow(
      id: data.id.present ? data.id.value : this.id,
      pdfId: data.pdfId.present ? data.pdfId.value : this.pdfId,
      fp: data.fp.present ? data.fp.value : this.fp,
      qnum: data.qnum.present ? data.qnum.value : this.qnum,
      lastQnum: data.lastQnum.present ? data.lastQnum.value : this.lastQnum,
      favorite: data.favorite.present ? data.favorite.value : this.favorite,
      difficult: data.difficult.present ? data.difficult.value : this.difficult,
      marked: data.marked.present ? data.marked.value : this.marked,
      note: data.note.present ? data.note.value : this.note,
      timesWrong: data.timesWrong.present
          ? data.timesWrong.value
          : this.timesWrong,
      timesCorrect: data.timesCorrect.present
          ? data.timesCorrect.value
          : this.timesCorrect,
      timesSkipped: data.timesSkipped.present
          ? data.timesSkipped.value
          : this.timesSkipped,
      inMistakes: data.inMistakes.present
          ? data.inMistakes.value
          : this.inMistakes,
      inSkipped: data.inSkipped.present ? data.inSkipped.value : this.inSkipped,
      lastResult: data.lastResult.present
          ? data.lastResult.value
          : this.lastResult,
      lastSeen: data.lastSeen.present ? data.lastSeen.value : this.lastSeen,
      lastWrong: data.lastWrong.present ? data.lastWrong.value : this.lastWrong,
      stale: data.stale.present ? data.stale.value : this.stale,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QstateRow(')
          ..write('id: $id, ')
          ..write('pdfId: $pdfId, ')
          ..write('fp: $fp, ')
          ..write('qnum: $qnum, ')
          ..write('lastQnum: $lastQnum, ')
          ..write('favorite: $favorite, ')
          ..write('difficult: $difficult, ')
          ..write('marked: $marked, ')
          ..write('note: $note, ')
          ..write('timesWrong: $timesWrong, ')
          ..write('timesCorrect: $timesCorrect, ')
          ..write('timesSkipped: $timesSkipped, ')
          ..write('inMistakes: $inMistakes, ')
          ..write('inSkipped: $inSkipped, ')
          ..write('lastResult: $lastResult, ')
          ..write('lastSeen: $lastSeen, ')
          ..write('lastWrong: $lastWrong, ')
          ..write('stale: $stale, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pdfId,
    fp,
    qnum,
    lastQnum,
    favorite,
    difficult,
    marked,
    note,
    timesWrong,
    timesCorrect,
    timesSkipped,
    inMistakes,
    inSkipped,
    lastResult,
    lastSeen,
    lastWrong,
    stale,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QstateRow &&
          other.id == this.id &&
          other.pdfId == this.pdfId &&
          other.fp == this.fp &&
          other.qnum == this.qnum &&
          other.lastQnum == this.lastQnum &&
          other.favorite == this.favorite &&
          other.difficult == this.difficult &&
          other.marked == this.marked &&
          other.note == this.note &&
          other.timesWrong == this.timesWrong &&
          other.timesCorrect == this.timesCorrect &&
          other.timesSkipped == this.timesSkipped &&
          other.inMistakes == this.inMistakes &&
          other.inSkipped == this.inSkipped &&
          other.lastResult == this.lastResult &&
          other.lastSeen == this.lastSeen &&
          other.lastWrong == this.lastWrong &&
          other.stale == this.stale &&
          other.updatedAt == this.updatedAt);
}

class QstateTableCompanion extends UpdateCompanion<QstateRow> {
  final Value<int> id;
  final Value<int> pdfId;
  final Value<String> fp;
  final Value<int?> qnum;
  final Value<int?> lastQnum;
  final Value<int> favorite;
  final Value<int> difficult;
  final Value<int> marked;
  final Value<String> note;
  final Value<int> timesWrong;
  final Value<int> timesCorrect;
  final Value<int> timesSkipped;
  final Value<int> inMistakes;
  final Value<int> inSkipped;
  final Value<String?> lastResult;
  final Value<String?> lastSeen;
  final Value<String?> lastWrong;
  final Value<int> stale;
  final Value<String?> updatedAt;
  const QstateTableCompanion({
    this.id = const Value.absent(),
    this.pdfId = const Value.absent(),
    this.fp = const Value.absent(),
    this.qnum = const Value.absent(),
    this.lastQnum = const Value.absent(),
    this.favorite = const Value.absent(),
    this.difficult = const Value.absent(),
    this.marked = const Value.absent(),
    this.note = const Value.absent(),
    this.timesWrong = const Value.absent(),
    this.timesCorrect = const Value.absent(),
    this.timesSkipped = const Value.absent(),
    this.inMistakes = const Value.absent(),
    this.inSkipped = const Value.absent(),
    this.lastResult = const Value.absent(),
    this.lastSeen = const Value.absent(),
    this.lastWrong = const Value.absent(),
    this.stale = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  QstateTableCompanion.insert({
    this.id = const Value.absent(),
    required int pdfId,
    required String fp,
    this.qnum = const Value.absent(),
    this.lastQnum = const Value.absent(),
    this.favorite = const Value.absent(),
    this.difficult = const Value.absent(),
    this.marked = const Value.absent(),
    this.note = const Value.absent(),
    this.timesWrong = const Value.absent(),
    this.timesCorrect = const Value.absent(),
    this.timesSkipped = const Value.absent(),
    this.inMistakes = const Value.absent(),
    this.inSkipped = const Value.absent(),
    this.lastResult = const Value.absent(),
    this.lastSeen = const Value.absent(),
    this.lastWrong = const Value.absent(),
    this.stale = const Value.absent(),
    this.updatedAt = const Value.absent(),
  }) : pdfId = Value(pdfId),
       fp = Value(fp);
  static Insertable<QstateRow> custom({
    Expression<int>? id,
    Expression<int>? pdfId,
    Expression<String>? fp,
    Expression<int>? qnum,
    Expression<int>? lastQnum,
    Expression<int>? favorite,
    Expression<int>? difficult,
    Expression<int>? marked,
    Expression<String>? note,
    Expression<int>? timesWrong,
    Expression<int>? timesCorrect,
    Expression<int>? timesSkipped,
    Expression<int>? inMistakes,
    Expression<int>? inSkipped,
    Expression<String>? lastResult,
    Expression<String>? lastSeen,
    Expression<String>? lastWrong,
    Expression<int>? stale,
    Expression<String>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pdfId != null) 'pdf_id': pdfId,
      if (fp != null) 'fp': fp,
      if (qnum != null) 'qnum': qnum,
      if (lastQnum != null) 'last_qnum': lastQnum,
      if (favorite != null) 'favorite': favorite,
      if (difficult != null) 'difficult': difficult,
      if (marked != null) 'marked': marked,
      if (note != null) 'note': note,
      if (timesWrong != null) 'times_wrong': timesWrong,
      if (timesCorrect != null) 'times_correct': timesCorrect,
      if (timesSkipped != null) 'times_skipped': timesSkipped,
      if (inMistakes != null) 'in_mistakes': inMistakes,
      if (inSkipped != null) 'in_skipped': inSkipped,
      if (lastResult != null) 'last_result': lastResult,
      if (lastSeen != null) 'last_seen': lastSeen,
      if (lastWrong != null) 'last_wrong': lastWrong,
      if (stale != null) 'stale': stale,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  QstateTableCompanion copyWith({
    Value<int>? id,
    Value<int>? pdfId,
    Value<String>? fp,
    Value<int?>? qnum,
    Value<int?>? lastQnum,
    Value<int>? favorite,
    Value<int>? difficult,
    Value<int>? marked,
    Value<String>? note,
    Value<int>? timesWrong,
    Value<int>? timesCorrect,
    Value<int>? timesSkipped,
    Value<int>? inMistakes,
    Value<int>? inSkipped,
    Value<String?>? lastResult,
    Value<String?>? lastSeen,
    Value<String?>? lastWrong,
    Value<int>? stale,
    Value<String?>? updatedAt,
  }) {
    return QstateTableCompanion(
      id: id ?? this.id,
      pdfId: pdfId ?? this.pdfId,
      fp: fp ?? this.fp,
      qnum: qnum ?? this.qnum,
      lastQnum: lastQnum ?? this.lastQnum,
      favorite: favorite ?? this.favorite,
      difficult: difficult ?? this.difficult,
      marked: marked ?? this.marked,
      note: note ?? this.note,
      timesWrong: timesWrong ?? this.timesWrong,
      timesCorrect: timesCorrect ?? this.timesCorrect,
      timesSkipped: timesSkipped ?? this.timesSkipped,
      inMistakes: inMistakes ?? this.inMistakes,
      inSkipped: inSkipped ?? this.inSkipped,
      lastResult: lastResult ?? this.lastResult,
      lastSeen: lastSeen ?? this.lastSeen,
      lastWrong: lastWrong ?? this.lastWrong,
      stale: stale ?? this.stale,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pdfId.present) {
      map['pdf_id'] = Variable<int>(pdfId.value);
    }
    if (fp.present) {
      map['fp'] = Variable<String>(fp.value);
    }
    if (qnum.present) {
      map['qnum'] = Variable<int>(qnum.value);
    }
    if (lastQnum.present) {
      map['last_qnum'] = Variable<int>(lastQnum.value);
    }
    if (favorite.present) {
      map['favorite'] = Variable<int>(favorite.value);
    }
    if (difficult.present) {
      map['difficult'] = Variable<int>(difficult.value);
    }
    if (marked.present) {
      map['marked'] = Variable<int>(marked.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (timesWrong.present) {
      map['times_wrong'] = Variable<int>(timesWrong.value);
    }
    if (timesCorrect.present) {
      map['times_correct'] = Variable<int>(timesCorrect.value);
    }
    if (timesSkipped.present) {
      map['times_skipped'] = Variable<int>(timesSkipped.value);
    }
    if (inMistakes.present) {
      map['in_mistakes'] = Variable<int>(inMistakes.value);
    }
    if (inSkipped.present) {
      map['in_skipped'] = Variable<int>(inSkipped.value);
    }
    if (lastResult.present) {
      map['last_result'] = Variable<String>(lastResult.value);
    }
    if (lastSeen.present) {
      map['last_seen'] = Variable<String>(lastSeen.value);
    }
    if (lastWrong.present) {
      map['last_wrong'] = Variable<String>(lastWrong.value);
    }
    if (stale.present) {
      map['stale'] = Variable<int>(stale.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QstateTableCompanion(')
          ..write('id: $id, ')
          ..write('pdfId: $pdfId, ')
          ..write('fp: $fp, ')
          ..write('qnum: $qnum, ')
          ..write('lastQnum: $lastQnum, ')
          ..write('favorite: $favorite, ')
          ..write('difficult: $difficult, ')
          ..write('marked: $marked, ')
          ..write('note: $note, ')
          ..write('timesWrong: $timesWrong, ')
          ..write('timesCorrect: $timesCorrect, ')
          ..write('timesSkipped: $timesSkipped, ')
          ..write('inMistakes: $inMistakes, ')
          ..write('inSkipped: $inSkipped, ')
          ..write('lastResult: $lastResult, ')
          ..write('lastSeen: $lastSeen, ')
          ..write('lastWrong: $lastWrong, ')
          ..write('stale: $stale, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $ExamsTableTable extends ExamsTable
    with TableInfo<$ExamsTableTable, ExamsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _pdfIdMeta = const VerificationMeta('pdfId');
  @override
  late final GeneratedColumn<int> pdfId = GeneratedColumn<int>(
    'pdf_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pdfNameMeta = const VerificationMeta(
    'pdfName',
  );
  @override
  late final GeneratedColumn<String> pdfName = GeneratedColumn<String>(
    'pdf_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('exam'),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<String> startedAt = GeneratedColumn<String>(
    'started_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<String> finishedAt = GeneratedColumn<String>(
    'finished_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nQuestionsMeta = const VerificationMeta(
    'nQuestions',
  );
  @override
  late final GeneratedColumn<int> nQuestions = GeneratedColumn<int>(
    'n_questions',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _correctMeta = const VerificationMeta(
    'correct',
  );
  @override
  late final GeneratedColumn<int> correct = GeneratedColumn<int>(
    'correct',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wrongMeta = const VerificationMeta('wrong');
  @override
  late final GeneratedColumn<int> wrong = GeneratedColumn<int>(
    'wrong',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unansweredMeta = const VerificationMeta(
    'unanswered',
  );
  @override
  late final GeneratedColumn<int> unanswered = GeneratedColumn<int>(
    'unanswered',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scoreMeta = const VerificationMeta('score');
  @override
  late final GeneratedColumn<double> score = GeneratedColumn<double>(
    'score',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMeta = const VerificationMeta(
    'duration',
  );
  @override
  late final GeneratedColumn<double> duration = GeneratedColumn<double>(
    'duration',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _configMeta = const VerificationMeta('config');
  @override
  late final GeneratedColumn<String> config = GeneratedColumn<String>(
    'config',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pdfId,
    pdfName,
    mode,
    kind,
    source,
    startedAt,
    finishedAt,
    nQuestions,
    correct,
    wrong,
    unanswered,
    score,
    duration,
    config,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exams';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExamsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pdf_id')) {
      context.handle(
        _pdfIdMeta,
        pdfId.isAcceptableOrUnknown(data['pdf_id']!, _pdfIdMeta),
      );
    }
    if (data.containsKey('pdf_name')) {
      context.handle(
        _pdfNameMeta,
        pdfName.isAcceptableOrUnknown(data['pdf_name']!, _pdfNameMeta),
      );
    } else if (isInserting) {
      context.missing(_pdfNameMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_finishedAtMeta);
    }
    if (data.containsKey('n_questions')) {
      context.handle(
        _nQuestionsMeta,
        nQuestions.isAcceptableOrUnknown(data['n_questions']!, _nQuestionsMeta),
      );
    } else if (isInserting) {
      context.missing(_nQuestionsMeta);
    }
    if (data.containsKey('correct')) {
      context.handle(
        _correctMeta,
        correct.isAcceptableOrUnknown(data['correct']!, _correctMeta),
      );
    } else if (isInserting) {
      context.missing(_correctMeta);
    }
    if (data.containsKey('wrong')) {
      context.handle(
        _wrongMeta,
        wrong.isAcceptableOrUnknown(data['wrong']!, _wrongMeta),
      );
    } else if (isInserting) {
      context.missing(_wrongMeta);
    }
    if (data.containsKey('unanswered')) {
      context.handle(
        _unansweredMeta,
        unanswered.isAcceptableOrUnknown(data['unanswered']!, _unansweredMeta),
      );
    } else if (isInserting) {
      context.missing(_unansweredMeta);
    }
    if (data.containsKey('score')) {
      context.handle(
        _scoreMeta,
        score.isAcceptableOrUnknown(data['score']!, _scoreMeta),
      );
    } else if (isInserting) {
      context.missing(_scoreMeta);
    }
    if (data.containsKey('duration')) {
      context.handle(
        _durationMeta,
        duration.isAcceptableOrUnknown(data['duration']!, _durationMeta),
      );
    }
    if (data.containsKey('config')) {
      context.handle(
        _configMeta,
        config.isAcceptableOrUnknown(data['config']!, _configMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExamsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExamsRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      pdfId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pdf_id'],
      ),
      pdfName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pdf_name'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}started_at'],
      ),
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}finished_at'],
      )!,
      nQuestions: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}n_questions'],
      )!,
      correct: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}correct'],
      )!,
      wrong: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}wrong'],
      )!,
      unanswered: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unanswered'],
      )!,
      score: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}score'],
      )!,
      duration: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}duration'],
      )!,
      config: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config'],
      ),
    );
  }

  @override
  $ExamsTableTable createAlias(String alias) {
    return $ExamsTableTable(attachedDatabase, alias);
  }
}

class ExamsRow extends DataClass implements Insertable<ExamsRow> {
  final int id;
  final int? pdfId;
  final String pdfName;
  final String mode;
  final String kind;
  final String? source;
  final String? startedAt;
  final String finishedAt;
  final int nQuestions;
  final int correct;
  final int wrong;
  final int unanswered;
  final double score;
  final double duration;
  final String? config;
  const ExamsRow({
    required this.id,
    this.pdfId,
    required this.pdfName,
    required this.mode,
    required this.kind,
    this.source,
    this.startedAt,
    required this.finishedAt,
    required this.nQuestions,
    required this.correct,
    required this.wrong,
    required this.unanswered,
    required this.score,
    required this.duration,
    this.config,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || pdfId != null) {
      map['pdf_id'] = Variable<int>(pdfId);
    }
    map['pdf_name'] = Variable<String>(pdfName);
    map['mode'] = Variable<String>(mode);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || source != null) {
      map['source'] = Variable<String>(source);
    }
    if (!nullToAbsent || startedAt != null) {
      map['started_at'] = Variable<String>(startedAt);
    }
    map['finished_at'] = Variable<String>(finishedAt);
    map['n_questions'] = Variable<int>(nQuestions);
    map['correct'] = Variable<int>(correct);
    map['wrong'] = Variable<int>(wrong);
    map['unanswered'] = Variable<int>(unanswered);
    map['score'] = Variable<double>(score);
    map['duration'] = Variable<double>(duration);
    if (!nullToAbsent || config != null) {
      map['config'] = Variable<String>(config);
    }
    return map;
  }

  ExamsTableCompanion toCompanion(bool nullToAbsent) {
    return ExamsTableCompanion(
      id: Value(id),
      pdfId: pdfId == null && nullToAbsent
          ? const Value.absent()
          : Value(pdfId),
      pdfName: Value(pdfName),
      mode: Value(mode),
      kind: Value(kind),
      source: source == null && nullToAbsent
          ? const Value.absent()
          : Value(source),
      startedAt: startedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startedAt),
      finishedAt: Value(finishedAt),
      nQuestions: Value(nQuestions),
      correct: Value(correct),
      wrong: Value(wrong),
      unanswered: Value(unanswered),
      score: Value(score),
      duration: Value(duration),
      config: config == null && nullToAbsent
          ? const Value.absent()
          : Value(config),
    );
  }

  factory ExamsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExamsRow(
      id: serializer.fromJson<int>(json['id']),
      pdfId: serializer.fromJson<int?>(json['pdfId']),
      pdfName: serializer.fromJson<String>(json['pdfName']),
      mode: serializer.fromJson<String>(json['mode']),
      kind: serializer.fromJson<String>(json['kind']),
      source: serializer.fromJson<String?>(json['source']),
      startedAt: serializer.fromJson<String?>(json['startedAt']),
      finishedAt: serializer.fromJson<String>(json['finishedAt']),
      nQuestions: serializer.fromJson<int>(json['nQuestions']),
      correct: serializer.fromJson<int>(json['correct']),
      wrong: serializer.fromJson<int>(json['wrong']),
      unanswered: serializer.fromJson<int>(json['unanswered']),
      score: serializer.fromJson<double>(json['score']),
      duration: serializer.fromJson<double>(json['duration']),
      config: serializer.fromJson<String?>(json['config']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'pdfId': serializer.toJson<int?>(pdfId),
      'pdfName': serializer.toJson<String>(pdfName),
      'mode': serializer.toJson<String>(mode),
      'kind': serializer.toJson<String>(kind),
      'source': serializer.toJson<String?>(source),
      'startedAt': serializer.toJson<String?>(startedAt),
      'finishedAt': serializer.toJson<String>(finishedAt),
      'nQuestions': serializer.toJson<int>(nQuestions),
      'correct': serializer.toJson<int>(correct),
      'wrong': serializer.toJson<int>(wrong),
      'unanswered': serializer.toJson<int>(unanswered),
      'score': serializer.toJson<double>(score),
      'duration': serializer.toJson<double>(duration),
      'config': serializer.toJson<String?>(config),
    };
  }

  ExamsRow copyWith({
    int? id,
    Value<int?> pdfId = const Value.absent(),
    String? pdfName,
    String? mode,
    String? kind,
    Value<String?> source = const Value.absent(),
    Value<String?> startedAt = const Value.absent(),
    String? finishedAt,
    int? nQuestions,
    int? correct,
    int? wrong,
    int? unanswered,
    double? score,
    double? duration,
    Value<String?> config = const Value.absent(),
  }) => ExamsRow(
    id: id ?? this.id,
    pdfId: pdfId.present ? pdfId.value : this.pdfId,
    pdfName: pdfName ?? this.pdfName,
    mode: mode ?? this.mode,
    kind: kind ?? this.kind,
    source: source.present ? source.value : this.source,
    startedAt: startedAt.present ? startedAt.value : this.startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    nQuestions: nQuestions ?? this.nQuestions,
    correct: correct ?? this.correct,
    wrong: wrong ?? this.wrong,
    unanswered: unanswered ?? this.unanswered,
    score: score ?? this.score,
    duration: duration ?? this.duration,
    config: config.present ? config.value : this.config,
  );
  ExamsRow copyWithCompanion(ExamsTableCompanion data) {
    return ExamsRow(
      id: data.id.present ? data.id.value : this.id,
      pdfId: data.pdfId.present ? data.pdfId.value : this.pdfId,
      pdfName: data.pdfName.present ? data.pdfName.value : this.pdfName,
      mode: data.mode.present ? data.mode.value : this.mode,
      kind: data.kind.present ? data.kind.value : this.kind,
      source: data.source.present ? data.source.value : this.source,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      nQuestions: data.nQuestions.present
          ? data.nQuestions.value
          : this.nQuestions,
      correct: data.correct.present ? data.correct.value : this.correct,
      wrong: data.wrong.present ? data.wrong.value : this.wrong,
      unanswered: data.unanswered.present
          ? data.unanswered.value
          : this.unanswered,
      score: data.score.present ? data.score.value : this.score,
      duration: data.duration.present ? data.duration.value : this.duration,
      config: data.config.present ? data.config.value : this.config,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExamsRow(')
          ..write('id: $id, ')
          ..write('pdfId: $pdfId, ')
          ..write('pdfName: $pdfName, ')
          ..write('mode: $mode, ')
          ..write('kind: $kind, ')
          ..write('source: $source, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('nQuestions: $nQuestions, ')
          ..write('correct: $correct, ')
          ..write('wrong: $wrong, ')
          ..write('unanswered: $unanswered, ')
          ..write('score: $score, ')
          ..write('duration: $duration, ')
          ..write('config: $config')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pdfId,
    pdfName,
    mode,
    kind,
    source,
    startedAt,
    finishedAt,
    nQuestions,
    correct,
    wrong,
    unanswered,
    score,
    duration,
    config,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamsRow &&
          other.id == this.id &&
          other.pdfId == this.pdfId &&
          other.pdfName == this.pdfName &&
          other.mode == this.mode &&
          other.kind == this.kind &&
          other.source == this.source &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.nQuestions == this.nQuestions &&
          other.correct == this.correct &&
          other.wrong == this.wrong &&
          other.unanswered == this.unanswered &&
          other.score == this.score &&
          other.duration == this.duration &&
          other.config == this.config);
}

class ExamsTableCompanion extends UpdateCompanion<ExamsRow> {
  final Value<int> id;
  final Value<int?> pdfId;
  final Value<String> pdfName;
  final Value<String> mode;
  final Value<String> kind;
  final Value<String?> source;
  final Value<String?> startedAt;
  final Value<String> finishedAt;
  final Value<int> nQuestions;
  final Value<int> correct;
  final Value<int> wrong;
  final Value<int> unanswered;
  final Value<double> score;
  final Value<double> duration;
  final Value<String?> config;
  const ExamsTableCompanion({
    this.id = const Value.absent(),
    this.pdfId = const Value.absent(),
    this.pdfName = const Value.absent(),
    this.mode = const Value.absent(),
    this.kind = const Value.absent(),
    this.source = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.nQuestions = const Value.absent(),
    this.correct = const Value.absent(),
    this.wrong = const Value.absent(),
    this.unanswered = const Value.absent(),
    this.score = const Value.absent(),
    this.duration = const Value.absent(),
    this.config = const Value.absent(),
  });
  ExamsTableCompanion.insert({
    this.id = const Value.absent(),
    this.pdfId = const Value.absent(),
    required String pdfName,
    required String mode,
    this.kind = const Value.absent(),
    this.source = const Value.absent(),
    this.startedAt = const Value.absent(),
    required String finishedAt,
    required int nQuestions,
    required int correct,
    required int wrong,
    required int unanswered,
    required double score,
    this.duration = const Value.absent(),
    this.config = const Value.absent(),
  }) : pdfName = Value(pdfName),
       mode = Value(mode),
       finishedAt = Value(finishedAt),
       nQuestions = Value(nQuestions),
       correct = Value(correct),
       wrong = Value(wrong),
       unanswered = Value(unanswered),
       score = Value(score);
  static Insertable<ExamsRow> custom({
    Expression<int>? id,
    Expression<int>? pdfId,
    Expression<String>? pdfName,
    Expression<String>? mode,
    Expression<String>? kind,
    Expression<String>? source,
    Expression<String>? startedAt,
    Expression<String>? finishedAt,
    Expression<int>? nQuestions,
    Expression<int>? correct,
    Expression<int>? wrong,
    Expression<int>? unanswered,
    Expression<double>? score,
    Expression<double>? duration,
    Expression<String>? config,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pdfId != null) 'pdf_id': pdfId,
      if (pdfName != null) 'pdf_name': pdfName,
      if (mode != null) 'mode': mode,
      if (kind != null) 'kind': kind,
      if (source != null) 'source': source,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (nQuestions != null) 'n_questions': nQuestions,
      if (correct != null) 'correct': correct,
      if (wrong != null) 'wrong': wrong,
      if (unanswered != null) 'unanswered': unanswered,
      if (score != null) 'score': score,
      if (duration != null) 'duration': duration,
      if (config != null) 'config': config,
    });
  }

  ExamsTableCompanion copyWith({
    Value<int>? id,
    Value<int?>? pdfId,
    Value<String>? pdfName,
    Value<String>? mode,
    Value<String>? kind,
    Value<String?>? source,
    Value<String?>? startedAt,
    Value<String>? finishedAt,
    Value<int>? nQuestions,
    Value<int>? correct,
    Value<int>? wrong,
    Value<int>? unanswered,
    Value<double>? score,
    Value<double>? duration,
    Value<String?>? config,
  }) {
    return ExamsTableCompanion(
      id: id ?? this.id,
      pdfId: pdfId ?? this.pdfId,
      pdfName: pdfName ?? this.pdfName,
      mode: mode ?? this.mode,
      kind: kind ?? this.kind,
      source: source ?? this.source,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      nQuestions: nQuestions ?? this.nQuestions,
      correct: correct ?? this.correct,
      wrong: wrong ?? this.wrong,
      unanswered: unanswered ?? this.unanswered,
      score: score ?? this.score,
      duration: duration ?? this.duration,
      config: config ?? this.config,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pdfId.present) {
      map['pdf_id'] = Variable<int>(pdfId.value);
    }
    if (pdfName.present) {
      map['pdf_name'] = Variable<String>(pdfName.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<String>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<String>(finishedAt.value);
    }
    if (nQuestions.present) {
      map['n_questions'] = Variable<int>(nQuestions.value);
    }
    if (correct.present) {
      map['correct'] = Variable<int>(correct.value);
    }
    if (wrong.present) {
      map['wrong'] = Variable<int>(wrong.value);
    }
    if (unanswered.present) {
      map['unanswered'] = Variable<int>(unanswered.value);
    }
    if (score.present) {
      map['score'] = Variable<double>(score.value);
    }
    if (duration.present) {
      map['duration'] = Variable<double>(duration.value);
    }
    if (config.present) {
      map['config'] = Variable<String>(config.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamsTableCompanion(')
          ..write('id: $id, ')
          ..write('pdfId: $pdfId, ')
          ..write('pdfName: $pdfName, ')
          ..write('mode: $mode, ')
          ..write('kind: $kind, ')
          ..write('source: $source, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('nQuestions: $nQuestions, ')
          ..write('correct: $correct, ')
          ..write('wrong: $wrong, ')
          ..write('unanswered: $unanswered, ')
          ..write('score: $score, ')
          ..write('duration: $duration, ')
          ..write('config: $config')
          ..write(')'))
        .toString();
  }
}

class $ExamAnswersTableTable extends ExamAnswersTable
    with TableInfo<$ExamAnswersTableTable, ExamAnswersRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamAnswersTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _examIdMeta = const VerificationMeta('examId');
  @override
  late final GeneratedColumn<int> examId = GeneratedColumn<int>(
    'exam_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exams (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _posMeta = const VerificationMeta('pos');
  @override
  late final GeneratedColumn<int> pos = GeneratedColumn<int>(
    'pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qnumMeta = const VerificationMeta('qnum');
  @override
  late final GeneratedColumn<int> qnum = GeneratedColumn<int>(
    'qnum',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fpMeta = const VerificationMeta('fp');
  @override
  late final GeneratedColumn<String> fp = GeneratedColumn<String>(
    'fp',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _chosenMeta = const VerificationMeta('chosen');
  @override
  late final GeneratedColumn<int> chosen = GeneratedColumn<int>(
    'chosen',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _correctMeta = const VerificationMeta(
    'correct',
  );
  @override
  late final GeneratedColumn<int> correct = GeneratedColumn<int>(
    'correct',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _flaggedMeta = const VerificationMeta(
    'flagged',
  );
  @override
  late final GeneratedColumn<int> flagged = GeneratedColumn<int>(
    'flagged',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _optOrderMeta = const VerificationMeta(
    'optOrder',
  );
  @override
  late final GeneratedColumn<String> optOrder = GeneratedColumn<String>(
    'opt_order',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    examId,
    pos,
    qnum,
    fp,
    chosen,
    correct,
    flagged,
    optOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exam_answers';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExamAnswersRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('exam_id')) {
      context.handle(
        _examIdMeta,
        examId.isAcceptableOrUnknown(data['exam_id']!, _examIdMeta),
      );
    } else if (isInserting) {
      context.missing(_examIdMeta);
    }
    if (data.containsKey('pos')) {
      context.handle(
        _posMeta,
        pos.isAcceptableOrUnknown(data['pos']!, _posMeta),
      );
    } else if (isInserting) {
      context.missing(_posMeta);
    }
    if (data.containsKey('qnum')) {
      context.handle(
        _qnumMeta,
        qnum.isAcceptableOrUnknown(data['qnum']!, _qnumMeta),
      );
    } else if (isInserting) {
      context.missing(_qnumMeta);
    }
    if (data.containsKey('fp')) {
      context.handle(_fpMeta, fp.isAcceptableOrUnknown(data['fp']!, _fpMeta));
    }
    if (data.containsKey('chosen')) {
      context.handle(
        _chosenMeta,
        chosen.isAcceptableOrUnknown(data['chosen']!, _chosenMeta),
      );
    }
    if (data.containsKey('correct')) {
      context.handle(
        _correctMeta,
        correct.isAcceptableOrUnknown(data['correct']!, _correctMeta),
      );
    }
    if (data.containsKey('flagged')) {
      context.handle(
        _flaggedMeta,
        flagged.isAcceptableOrUnknown(data['flagged']!, _flaggedMeta),
      );
    }
    if (data.containsKey('opt_order')) {
      context.handle(
        _optOrderMeta,
        optOrder.isAcceptableOrUnknown(data['opt_order']!, _optOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {examId, pos};
  @override
  ExamAnswersRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExamAnswersRow(
      examId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}exam_id'],
      )!,
      pos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pos'],
      )!,
      qnum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}qnum'],
      )!,
      fp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fp'],
      ),
      chosen: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chosen'],
      ),
      correct: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}correct'],
      )!,
      flagged: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}flagged'],
      )!,
      optOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}opt_order'],
      ),
    );
  }

  @override
  $ExamAnswersTableTable createAlias(String alias) {
    return $ExamAnswersTableTable(attachedDatabase, alias);
  }
}

class ExamAnswersRow extends DataClass implements Insertable<ExamAnswersRow> {
  final int examId;
  final int pos;
  final int qnum;
  final String? fp;
  final int? chosen;
  final int correct;
  final int flagged;
  final String? optOrder;
  const ExamAnswersRow({
    required this.examId,
    required this.pos,
    required this.qnum,
    this.fp,
    this.chosen,
    required this.correct,
    required this.flagged,
    this.optOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['exam_id'] = Variable<int>(examId);
    map['pos'] = Variable<int>(pos);
    map['qnum'] = Variable<int>(qnum);
    if (!nullToAbsent || fp != null) {
      map['fp'] = Variable<String>(fp);
    }
    if (!nullToAbsent || chosen != null) {
      map['chosen'] = Variable<int>(chosen);
    }
    map['correct'] = Variable<int>(correct);
    map['flagged'] = Variable<int>(flagged);
    if (!nullToAbsent || optOrder != null) {
      map['opt_order'] = Variable<String>(optOrder);
    }
    return map;
  }

  ExamAnswersTableCompanion toCompanion(bool nullToAbsent) {
    return ExamAnswersTableCompanion(
      examId: Value(examId),
      pos: Value(pos),
      qnum: Value(qnum),
      fp: fp == null && nullToAbsent ? const Value.absent() : Value(fp),
      chosen: chosen == null && nullToAbsent
          ? const Value.absent()
          : Value(chosen),
      correct: Value(correct),
      flagged: Value(flagged),
      optOrder: optOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(optOrder),
    );
  }

  factory ExamAnswersRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExamAnswersRow(
      examId: serializer.fromJson<int>(json['examId']),
      pos: serializer.fromJson<int>(json['pos']),
      qnum: serializer.fromJson<int>(json['qnum']),
      fp: serializer.fromJson<String?>(json['fp']),
      chosen: serializer.fromJson<int?>(json['chosen']),
      correct: serializer.fromJson<int>(json['correct']),
      flagged: serializer.fromJson<int>(json['flagged']),
      optOrder: serializer.fromJson<String?>(json['optOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'examId': serializer.toJson<int>(examId),
      'pos': serializer.toJson<int>(pos),
      'qnum': serializer.toJson<int>(qnum),
      'fp': serializer.toJson<String?>(fp),
      'chosen': serializer.toJson<int?>(chosen),
      'correct': serializer.toJson<int>(correct),
      'flagged': serializer.toJson<int>(flagged),
      'optOrder': serializer.toJson<String?>(optOrder),
    };
  }

  ExamAnswersRow copyWith({
    int? examId,
    int? pos,
    int? qnum,
    Value<String?> fp = const Value.absent(),
    Value<int?> chosen = const Value.absent(),
    int? correct,
    int? flagged,
    Value<String?> optOrder = const Value.absent(),
  }) => ExamAnswersRow(
    examId: examId ?? this.examId,
    pos: pos ?? this.pos,
    qnum: qnum ?? this.qnum,
    fp: fp.present ? fp.value : this.fp,
    chosen: chosen.present ? chosen.value : this.chosen,
    correct: correct ?? this.correct,
    flagged: flagged ?? this.flagged,
    optOrder: optOrder.present ? optOrder.value : this.optOrder,
  );
  ExamAnswersRow copyWithCompanion(ExamAnswersTableCompanion data) {
    return ExamAnswersRow(
      examId: data.examId.present ? data.examId.value : this.examId,
      pos: data.pos.present ? data.pos.value : this.pos,
      qnum: data.qnum.present ? data.qnum.value : this.qnum,
      fp: data.fp.present ? data.fp.value : this.fp,
      chosen: data.chosen.present ? data.chosen.value : this.chosen,
      correct: data.correct.present ? data.correct.value : this.correct,
      flagged: data.flagged.present ? data.flagged.value : this.flagged,
      optOrder: data.optOrder.present ? data.optOrder.value : this.optOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExamAnswersRow(')
          ..write('examId: $examId, ')
          ..write('pos: $pos, ')
          ..write('qnum: $qnum, ')
          ..write('fp: $fp, ')
          ..write('chosen: $chosen, ')
          ..write('correct: $correct, ')
          ..write('flagged: $flagged, ')
          ..write('optOrder: $optOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(examId, pos, qnum, fp, chosen, correct, flagged, optOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamAnswersRow &&
          other.examId == this.examId &&
          other.pos == this.pos &&
          other.qnum == this.qnum &&
          other.fp == this.fp &&
          other.chosen == this.chosen &&
          other.correct == this.correct &&
          other.flagged == this.flagged &&
          other.optOrder == this.optOrder);
}

class ExamAnswersTableCompanion extends UpdateCompanion<ExamAnswersRow> {
  final Value<int> examId;
  final Value<int> pos;
  final Value<int> qnum;
  final Value<String?> fp;
  final Value<int?> chosen;
  final Value<int> correct;
  final Value<int> flagged;
  final Value<String?> optOrder;
  final Value<int> rowid;
  const ExamAnswersTableCompanion({
    this.examId = const Value.absent(),
    this.pos = const Value.absent(),
    this.qnum = const Value.absent(),
    this.fp = const Value.absent(),
    this.chosen = const Value.absent(),
    this.correct = const Value.absent(),
    this.flagged = const Value.absent(),
    this.optOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExamAnswersTableCompanion.insert({
    required int examId,
    required int pos,
    required int qnum,
    this.fp = const Value.absent(),
    this.chosen = const Value.absent(),
    this.correct = const Value.absent(),
    this.flagged = const Value.absent(),
    this.optOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : examId = Value(examId),
       pos = Value(pos),
       qnum = Value(qnum);
  static Insertable<ExamAnswersRow> custom({
    Expression<int>? examId,
    Expression<int>? pos,
    Expression<int>? qnum,
    Expression<String>? fp,
    Expression<int>? chosen,
    Expression<int>? correct,
    Expression<int>? flagged,
    Expression<String>? optOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (examId != null) 'exam_id': examId,
      if (pos != null) 'pos': pos,
      if (qnum != null) 'qnum': qnum,
      if (fp != null) 'fp': fp,
      if (chosen != null) 'chosen': chosen,
      if (correct != null) 'correct': correct,
      if (flagged != null) 'flagged': flagged,
      if (optOrder != null) 'opt_order': optOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExamAnswersTableCompanion copyWith({
    Value<int>? examId,
    Value<int>? pos,
    Value<int>? qnum,
    Value<String?>? fp,
    Value<int?>? chosen,
    Value<int>? correct,
    Value<int>? flagged,
    Value<String?>? optOrder,
    Value<int>? rowid,
  }) {
    return ExamAnswersTableCompanion(
      examId: examId ?? this.examId,
      pos: pos ?? this.pos,
      qnum: qnum ?? this.qnum,
      fp: fp ?? this.fp,
      chosen: chosen ?? this.chosen,
      correct: correct ?? this.correct,
      flagged: flagged ?? this.flagged,
      optOrder: optOrder ?? this.optOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (examId.present) {
      map['exam_id'] = Variable<int>(examId.value);
    }
    if (pos.present) {
      map['pos'] = Variable<int>(pos.value);
    }
    if (qnum.present) {
      map['qnum'] = Variable<int>(qnum.value);
    }
    if (fp.present) {
      map['fp'] = Variable<String>(fp.value);
    }
    if (chosen.present) {
      map['chosen'] = Variable<int>(chosen.value);
    }
    if (correct.present) {
      map['correct'] = Variable<int>(correct.value);
    }
    if (flagged.present) {
      map['flagged'] = Variable<int>(flagged.value);
    }
    if (optOrder.present) {
      map['opt_order'] = Variable<String>(optOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamAnswersTableCompanion(')
          ..write('examId: $examId, ')
          ..write('pos: $pos, ')
          ..write('qnum: $qnum, ')
          ..write('fp: $fp, ')
          ..write('chosen: $chosen, ')
          ..write('correct: $correct, ')
          ..write('flagged: $flagged, ')
          ..write('optOrder: $optOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionStateTableTable extends SessionStateTable
    with TableInfo<$SessionStateTableTable, SessionStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionStateTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, data, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionStateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}data'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SessionStateTableTable createAlias(String alias) {
    return $SessionStateTableTable(attachedDatabase, alias);
  }
}

class SessionStateRow extends DataClass implements Insertable<SessionStateRow> {
  final int id;
  final String data;
  final String updatedAt;
  const SessionStateRow({
    required this.id,
    required this.data,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['data'] = Variable<String>(data);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  SessionStateTableCompanion toCompanion(bool nullToAbsent) {
    return SessionStateTableCompanion(
      id: Value(id),
      data: Value(data),
      updatedAt: Value(updatedAt),
    );
  }

  factory SessionStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionStateRow(
      id: serializer.fromJson<int>(json['id']),
      data: serializer.fromJson<String>(json['data']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'data': serializer.toJson<String>(data),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  SessionStateRow copyWith({int? id, String? data, String? updatedAt}) =>
      SessionStateRow(
        id: id ?? this.id,
        data: data ?? this.data,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  SessionStateRow copyWithCompanion(SessionStateTableCompanion data) {
    return SessionStateRow(
      id: data.id.present ? data.id.value : this.id,
      data: data.data.present ? data.data.value : this.data,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionStateRow(')
          ..write('id: $id, ')
          ..write('data: $data, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, data, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionStateRow &&
          other.id == this.id &&
          other.data == this.data &&
          other.updatedAt == this.updatedAt);
}

class SessionStateTableCompanion extends UpdateCompanion<SessionStateRow> {
  final Value<int> id;
  final Value<String> data;
  final Value<String> updatedAt;
  const SessionStateTableCompanion({
    this.id = const Value.absent(),
    this.data = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  SessionStateTableCompanion.insert({
    this.id = const Value.absent(),
    required String data,
    required String updatedAt,
  }) : data = Value(data),
       updatedAt = Value(updatedAt);
  static Insertable<SessionStateRow> custom({
    Expression<int>? id,
    Expression<String>? data,
    Expression<String>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (data != null) 'data': data,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  SessionStateTableCompanion copyWith({
    Value<int>? id,
    Value<String>? data,
    Value<String>? updatedAt,
  }) {
    return SessionStateTableCompanion(
      id: id ?? this.id,
      data: data ?? this.data,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionStateTableCompanion(')
          ..write('id: $id, ')
          ..write('data: $data, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SettingsTableTable settingsTable = $SettingsTableTable(this);
  late final $CategoriesTableTable categoriesTable = $CategoriesTableTable(
    this,
  );
  late final $PdfsTableTable pdfsTable = $PdfsTableTable(this);
  late final $QstateTableTable qstateTable = $QstateTableTable(this);
  late final $ExamsTableTable examsTable = $ExamsTableTable(this);
  late final $ExamAnswersTableTable examAnswersTable = $ExamAnswersTableTable(
    this,
  );
  late final $SessionStateTableTable sessionStateTable =
      $SessionStateTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    settingsTable,
    categoriesTable,
    pdfsTable,
    qstateTable,
    examsTable,
    examAnswersTable,
    sessionStateTable,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('pdfs', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'exams',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('exam_answers', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$SettingsTableTableCreateCompanionBuilder =
    SettingsTableCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$SettingsTableTableUpdateCompanionBuilder =
    SettingsTableCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$SettingsTableTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTableTable> {
  $$SettingsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTableTable> {
  $$SettingsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTableTable> {
  $$SettingsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTableTable,
          SettingsRow,
          $$SettingsTableTableFilterComposer,
          $$SettingsTableTableOrderingComposer,
          $$SettingsTableTableAnnotationComposer,
          $$SettingsTableTableCreateCompanionBuilder,
          $$SettingsTableTableUpdateCompanionBuilder,
          (
            SettingsRow,
            BaseReferences<_$AppDatabase, $SettingsTableTable, SettingsRow>,
          ),
          SettingsRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableTableManager(_$AppDatabase db, $SettingsTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsTableCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SettingsTableCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTableTable, SettingsRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SettingsTableTable,
                    SettingsRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTableTable,
      SettingsRow,
      $$SettingsTableTableFilterComposer,
      $$SettingsTableTableOrderingComposer,
      $$SettingsTableTableAnnotationComposer,
      $$SettingsTableTableCreateCompanionBuilder,
      $$SettingsTableTableUpdateCompanionBuilder,
      (
        SettingsRow,
        BaseReferences<_$AppDatabase, $SettingsTableTable, SettingsRow>,
      ),
      SettingsRow,
      PrefetchHooks Function()
    >;
typedef $$CategoriesTableTableCreateCompanionBuilder =
    CategoriesTableCompanion Function({Value<int> id, required String name});
typedef $$CategoriesTableTableUpdateCompanionBuilder =
    CategoriesTableCompanion Function({Value<int> id, Value<String> name});

final class $$CategoriesTableTableReferences
    extends
        BaseReferences<_$AppDatabase, $CategoriesTableTable, CategoriesRow> {
  $$CategoriesTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$PdfsTableTable, List<PdfsRow>>
  _pdfsTableRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pdfsTable,
    aliasName: 'categories__id__pdfs__category_id',
  );

  $$PdfsTableTableProcessedTableManager get pdfsTableRefs {
    final manager = $$PdfsTableTableTableManager(
      $_db,
      $_db.pdfsTable,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_pdfsTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoriesTableTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriesTableTable> {
  $$CategoriesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> pdfsTableRefs(
    Expression<bool> Function($$PdfsTableTableFilterComposer f) f,
  ) {
    final $$PdfsTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pdfsTable,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfsTableTableFilterComposer(
            $db: $db,
            $table: $db.pdfsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriesTableTable> {
  $$CategoriesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriesTableTable> {
  $$CategoriesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  Expression<T> pdfsTableRefs<T extends Object>(
    Expression<T> Function($$PdfsTableTableAnnotationComposer a) f,
  ) {
    final $$PdfsTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pdfsTable,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfsTableTableAnnotationComposer(
            $db: $db,
            $table: $db.pdfsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriesTableTable,
          CategoriesRow,
          $$CategoriesTableTableFilterComposer,
          $$CategoriesTableTableOrderingComposer,
          $$CategoriesTableTableAnnotationComposer,
          $$CategoriesTableTableCreateCompanionBuilder,
          $$CategoriesTableTableUpdateCompanionBuilder,
          (CategoriesRow, $$CategoriesTableTableReferences),
          CategoriesRow,
          PrefetchHooks Function({bool pdfsTableRefs})
        > {
  $$CategoriesTableTableTableManager(
    _$AppDatabase db,
    $CategoriesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
          }) => CategoriesTableCompanion(id: id, name: name),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
          }) => CategoriesTableCompanion.insert(id: id, name: name),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTableTable, CategoriesRow>(table),
                  $$CategoriesTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pdfsTableRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (pdfsTableRefs) db.pdfsTable],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (pdfsTableRefs)
                    await $_getPrefetchedDataByColumns<
                      CategoriesRow,
                      $CategoriesTableTable,
                      PdfsRow,
                      $PdfsTableTable
                    >(
                      currentTable: table,
                      referencedTable: $$CategoriesTableTableReferences
                          ._pdfsTableRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CategoriesTableTableReferences(
                            db,
                            table,
                            p0,
                          ).pdfsTableRefs,
                      currentColumn: 'id',
                      referencedColumn: 'category_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CategoriesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriesTableTable,
      CategoriesRow,
      $$CategoriesTableTableFilterComposer,
      $$CategoriesTableTableOrderingComposer,
      $$CategoriesTableTableAnnotationComposer,
      $$CategoriesTableTableCreateCompanionBuilder,
      $$CategoriesTableTableUpdateCompanionBuilder,
      (CategoriesRow, $$CategoriesTableTableReferences),
      CategoriesRow,
      PrefetchHooks Function({bool pdfsTableRefs})
    >;
typedef $$PdfsTableTableCreateCompanionBuilder = PdfsTableCompanion Function({
  Value<int> id,
  required String path,
  required String pathKey,
  required String name,
  Value<int?> categoryId,
  Value<String?> sha256,
  Value<int?> size,
  Value<double?> mtime,
  Value<int> qCount,
  required String addedAt,
  Value<String?> lastOpened,
  Value<int> removed,
});
typedef $$PdfsTableTableUpdateCompanionBuilder = PdfsTableCompanion Function({
  Value<int> id,
  Value<String> path,
  Value<String> pathKey,
  Value<String> name,
  Value<int?> categoryId,
  Value<String?> sha256,
  Value<int?> size,
  Value<double?> mtime,
  Value<int> qCount,
  Value<String> addedAt,
  Value<String?> lastOpened,
  Value<int> removed,
});

final class $$PdfsTableTableReferences
    extends BaseReferences<_$AppDatabase, $PdfsTableTable, PdfsRow> {
  $$PdfsTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CategoriesTableTable _categoryIdTable(_$AppDatabase db) =>
      db.categoriesTable.createAlias('pdfs__category_id__categories__id');

  $$CategoriesTableTableProcessedTableManager? get categoryId {
    final $_column = $_itemColumn<int>('category_id');
    if ($_column == null) return null;
    final manager = $$CategoriesTableTableTableManager(
      $_db,
      $_db.categoriesTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$QstateTableTable, List<QstateRow>>
  _qstateTableRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.qstateTable,
    aliasName: 'pdfs__id__qstate__pdf_id',
  );

  $$QstateTableTableProcessedTableManager get qstateTableRefs {
    final manager = $$QstateTableTableTableManager(
      $_db,
      $_db.qstateTable,
    ).filter((f) => f.pdfId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_qstateTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PdfsTableTableFilterComposer
    extends Composer<_$AppDatabase, $PdfsTableTable> {
  $$PdfsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pathKey => $composableBuilder(
    column: $table.pathKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get mtime => $composableBuilder(
    column: $table.mtime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get qCount => $composableBuilder(
    column: $table.qCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastOpened => $composableBuilder(
    column: $table.lastOpened,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnFilters(column),
  );

  $$CategoriesTableTableFilterComposer get categoryId {
    final $$CategoriesTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoriesTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableTableFilterComposer(
            $db: $db,
            $table: $db.categoriesTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> qstateTableRefs(
    Expression<bool> Function($$QstateTableTableFilterComposer f) f,
  ) {
    final $$QstateTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.qstateTable,
      getReferencedColumn: (t) => t.pdfId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QstateTableTableFilterComposer(
            $db: $db,
            $table: $db.qstateTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PdfsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $PdfsTableTable> {
  $$PdfsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pathKey => $composableBuilder(
    column: $table.pathKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get mtime => $composableBuilder(
    column: $table.mtime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get qCount => $composableBuilder(
    column: $table.qCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastOpened => $composableBuilder(
    column: $table.lastOpened,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnOrderings(column),
  );

  $$CategoriesTableTableOrderingComposer get categoryId {
    final $$CategoriesTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoriesTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableTableOrderingComposer(
            $db: $db,
            $table: $db.categoriesTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PdfsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $PdfsTableTable> {
  $$PdfsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get pathKey =>
      $composableBuilder(column: $table.pathKey, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<double> get mtime =>
      $composableBuilder(column: $table.mtime, builder: (column) => column);

  GeneratedColumn<int> get qCount =>
      $composableBuilder(column: $table.qCount, builder: (column) => column);

  GeneratedColumn<String> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<String> get lastOpened => $composableBuilder(
    column: $table.lastOpened,
    builder: (column) => column,
  );

  GeneratedColumn<int> get removed =>
      $composableBuilder(column: $table.removed, builder: (column) => column);

  $$CategoriesTableTableAnnotationComposer get categoryId {
    final $$CategoriesTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoriesTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableTableAnnotationComposer(
            $db: $db,
            $table: $db.categoriesTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> qstateTableRefs<T extends Object>(
    Expression<T> Function($$QstateTableTableAnnotationComposer a) f,
  ) {
    final $$QstateTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.qstateTable,
      getReferencedColumn: (t) => t.pdfId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QstateTableTableAnnotationComposer(
            $db: $db,
            $table: $db.qstateTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PdfsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PdfsTableTable,
          PdfsRow,
          $$PdfsTableTableFilterComposer,
          $$PdfsTableTableOrderingComposer,
          $$PdfsTableTableAnnotationComposer,
          $$PdfsTableTableCreateCompanionBuilder,
          $$PdfsTableTableUpdateCompanionBuilder,
          (PdfsRow, $$PdfsTableTableReferences),
          PdfsRow,
          PrefetchHooks Function({bool categoryId, bool qstateTableRefs})
        > {
  $$PdfsTableTableTableManager(_$AppDatabase db, $PdfsTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PdfsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PdfsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PdfsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<String> pathKey = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> categoryId = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<double?> mtime = const Value.absent(),
                Value<int> qCount = const Value.absent(),
                Value<String> addedAt = const Value.absent(),
                Value<String?> lastOpened = const Value.absent(),
                Value<int> removed = const Value.absent(),
              }) => PdfsTableCompanion(
                id: id,
                path: path,
                pathKey: pathKey,
                name: name,
                categoryId: categoryId,
                sha256: sha256,
                size: size,
                mtime: mtime,
                qCount: qCount,
                addedAt: addedAt,
                lastOpened: lastOpened,
                removed: removed,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String path,
                required String pathKey,
                required String name,
                Value<int?> categoryId = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<double?> mtime = const Value.absent(),
                Value<int> qCount = const Value.absent(),
                required String addedAt,
                Value<String?> lastOpened = const Value.absent(),
                Value<int> removed = const Value.absent(),
              }) => PdfsTableCompanion.insert(
                id: id,
                path: path,
                pathKey: pathKey,
                name: name,
                categoryId: categoryId,
                sha256: sha256,
                size: size,
                mtime: mtime,
                qCount: qCount,
                addedAt: addedAt,
                lastOpened: lastOpened,
                removed: removed,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PdfsTableTable, PdfsRow>(table),
                  $$PdfsTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({categoryId = false, qstateTableRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (qstateTableRefs) db.qstateTable,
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
                        if (categoryId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.categoryId,
                            referencedTable: $$PdfsTableTableReferences
                                ._categoryIdTable(db),
                            referencedColumn: $$PdfsTableTableReferences
                                ._categoryIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (qstateTableRefs)
                        await $_getPrefetchedDataByColumns<
                          PdfsRow,
                          $PdfsTableTable,
                          QstateRow,
                          $QstateTableTable
                        >(
                          currentTable: table,
                          referencedTable: $$PdfsTableTableReferences
                              ._qstateTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PdfsTableTableReferences(
                                db,
                                table,
                                p0,
                              ).qstateTableRefs,
                          currentColumn: 'id',
                          referencedColumn: 'pdf_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PdfsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PdfsTableTable,
      PdfsRow,
      $$PdfsTableTableFilterComposer,
      $$PdfsTableTableOrderingComposer,
      $$PdfsTableTableAnnotationComposer,
      $$PdfsTableTableCreateCompanionBuilder,
      $$PdfsTableTableUpdateCompanionBuilder,
      (PdfsRow, $$PdfsTableTableReferences),
      PdfsRow,
      PrefetchHooks Function({bool categoryId, bool qstateTableRefs})
    >;
typedef $$QstateTableTableCreateCompanionBuilder =
    QstateTableCompanion Function({
      Value<int> id,
      required int pdfId,
      required String fp,
      Value<int?> qnum,
      Value<int?> lastQnum,
      Value<int> favorite,
      Value<int> difficult,
      Value<int> marked,
      Value<String> note,
      Value<int> timesWrong,
      Value<int> timesCorrect,
      Value<int> timesSkipped,
      Value<int> inMistakes,
      Value<int> inSkipped,
      Value<String?> lastResult,
      Value<String?> lastSeen,
      Value<String?> lastWrong,
      Value<int> stale,
      Value<String?> updatedAt,
    });
typedef $$QstateTableTableUpdateCompanionBuilder =
    QstateTableCompanion Function({
      Value<int> id,
      Value<int> pdfId,
      Value<String> fp,
      Value<int?> qnum,
      Value<int?> lastQnum,
      Value<int> favorite,
      Value<int> difficult,
      Value<int> marked,
      Value<String> note,
      Value<int> timesWrong,
      Value<int> timesCorrect,
      Value<int> timesSkipped,
      Value<int> inMistakes,
      Value<int> inSkipped,
      Value<String?> lastResult,
      Value<String?> lastSeen,
      Value<String?> lastWrong,
      Value<int> stale,
      Value<String?> updatedAt,
    });

final class $$QstateTableTableReferences
    extends BaseReferences<_$AppDatabase, $QstateTableTable, QstateRow> {
  $$QstateTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PdfsTableTable _pdfIdTable(_$AppDatabase db) =>
      db.pdfsTable.createAlias('qstate__pdf_id__pdfs__id');

  $$PdfsTableTableProcessedTableManager get pdfId {
    final $_column = $_itemColumn<int>('pdf_id')!;

    final manager = $$PdfsTableTableTableManager(
      $_db,
      $_db.pdfsTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pdfIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$QstateTableTableFilterComposer
    extends Composer<_$AppDatabase, $QstateTableTable> {
  $$QstateTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fp => $composableBuilder(
    column: $table.fp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get qnum => $composableBuilder(
    column: $table.qnum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastQnum => $composableBuilder(
    column: $table.lastQnum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get favorite => $composableBuilder(
    column: $table.favorite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get difficult => $composableBuilder(
    column: $table.difficult,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get marked => $composableBuilder(
    column: $table.marked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timesWrong => $composableBuilder(
    column: $table.timesWrong,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timesCorrect => $composableBuilder(
    column: $table.timesCorrect,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timesSkipped => $composableBuilder(
    column: $table.timesSkipped,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inMistakes => $composableBuilder(
    column: $table.inMistakes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inSkipped => $composableBuilder(
    column: $table.inSkipped,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastSeen => $composableBuilder(
    column: $table.lastSeen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastWrong => $composableBuilder(
    column: $table.lastWrong,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get stale => $composableBuilder(
    column: $table.stale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PdfsTableTableFilterComposer get pdfId {
    final $$PdfsTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfId,
      referencedTable: $db.pdfsTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfsTableTableFilterComposer(
            $db: $db,
            $table: $db.pdfsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QstateTableTableOrderingComposer
    extends Composer<_$AppDatabase, $QstateTableTable> {
  $$QstateTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fp => $composableBuilder(
    column: $table.fp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get qnum => $composableBuilder(
    column: $table.qnum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastQnum => $composableBuilder(
    column: $table.lastQnum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get favorite => $composableBuilder(
    column: $table.favorite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get difficult => $composableBuilder(
    column: $table.difficult,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get marked => $composableBuilder(
    column: $table.marked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timesWrong => $composableBuilder(
    column: $table.timesWrong,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timesCorrect => $composableBuilder(
    column: $table.timesCorrect,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timesSkipped => $composableBuilder(
    column: $table.timesSkipped,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inMistakes => $composableBuilder(
    column: $table.inMistakes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inSkipped => $composableBuilder(
    column: $table.inSkipped,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastSeen => $composableBuilder(
    column: $table.lastSeen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastWrong => $composableBuilder(
    column: $table.lastWrong,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get stale => $composableBuilder(
    column: $table.stale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PdfsTableTableOrderingComposer get pdfId {
    final $$PdfsTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfId,
      referencedTable: $db.pdfsTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfsTableTableOrderingComposer(
            $db: $db,
            $table: $db.pdfsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QstateTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $QstateTableTable> {
  $$QstateTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get fp =>
      $composableBuilder(column: $table.fp, builder: (column) => column);

  GeneratedColumn<int> get qnum =>
      $composableBuilder(column: $table.qnum, builder: (column) => column);

  GeneratedColumn<int> get lastQnum =>
      $composableBuilder(column: $table.lastQnum, builder: (column) => column);

  GeneratedColumn<int> get favorite =>
      $composableBuilder(column: $table.favorite, builder: (column) => column);

  GeneratedColumn<int> get difficult =>
      $composableBuilder(column: $table.difficult, builder: (column) => column);

  GeneratedColumn<int> get marked =>
      $composableBuilder(column: $table.marked, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get timesWrong => $composableBuilder(
    column: $table.timesWrong,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timesCorrect => $composableBuilder(
    column: $table.timesCorrect,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timesSkipped => $composableBuilder(
    column: $table.timesSkipped,
    builder: (column) => column,
  );

  GeneratedColumn<int> get inMistakes => $composableBuilder(
    column: $table.inMistakes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get inSkipped =>
      $composableBuilder(column: $table.inSkipped, builder: (column) => column);

  GeneratedColumn<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastSeen =>
      $composableBuilder(column: $table.lastSeen, builder: (column) => column);

  GeneratedColumn<String> get lastWrong =>
      $composableBuilder(column: $table.lastWrong, builder: (column) => column);

  GeneratedColumn<int> get stale =>
      $composableBuilder(column: $table.stale, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$PdfsTableTableAnnotationComposer get pdfId {
    final $$PdfsTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfId,
      referencedTable: $db.pdfsTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfsTableTableAnnotationComposer(
            $db: $db,
            $table: $db.pdfsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QstateTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QstateTableTable,
          QstateRow,
          $$QstateTableTableFilterComposer,
          $$QstateTableTableOrderingComposer,
          $$QstateTableTableAnnotationComposer,
          $$QstateTableTableCreateCompanionBuilder,
          $$QstateTableTableUpdateCompanionBuilder,
          (QstateRow, $$QstateTableTableReferences),
          QstateRow,
          PrefetchHooks Function({bool pdfId})
        > {
  $$QstateTableTableTableManager(_$AppDatabase db, $QstateTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QstateTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QstateTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QstateTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> pdfId = const Value.absent(),
                Value<String> fp = const Value.absent(),
                Value<int?> qnum = const Value.absent(),
                Value<int?> lastQnum = const Value.absent(),
                Value<int> favorite = const Value.absent(),
                Value<int> difficult = const Value.absent(),
                Value<int> marked = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> timesWrong = const Value.absent(),
                Value<int> timesCorrect = const Value.absent(),
                Value<int> timesSkipped = const Value.absent(),
                Value<int> inMistakes = const Value.absent(),
                Value<int> inSkipped = const Value.absent(),
                Value<String?> lastResult = const Value.absent(),
                Value<String?> lastSeen = const Value.absent(),
                Value<String?> lastWrong = const Value.absent(),
                Value<int> stale = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
              }) => QstateTableCompanion(
                id: id,
                pdfId: pdfId,
                fp: fp,
                qnum: qnum,
                lastQnum: lastQnum,
                favorite: favorite,
                difficult: difficult,
                marked: marked,
                note: note,
                timesWrong: timesWrong,
                timesCorrect: timesCorrect,
                timesSkipped: timesSkipped,
                inMistakes: inMistakes,
                inSkipped: inSkipped,
                lastResult: lastResult,
                lastSeen: lastSeen,
                lastWrong: lastWrong,
                stale: stale,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int pdfId,
                required String fp,
                Value<int?> qnum = const Value.absent(),
                Value<int?> lastQnum = const Value.absent(),
                Value<int> favorite = const Value.absent(),
                Value<int> difficult = const Value.absent(),
                Value<int> marked = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> timesWrong = const Value.absent(),
                Value<int> timesCorrect = const Value.absent(),
                Value<int> timesSkipped = const Value.absent(),
                Value<int> inMistakes = const Value.absent(),
                Value<int> inSkipped = const Value.absent(),
                Value<String?> lastResult = const Value.absent(),
                Value<String?> lastSeen = const Value.absent(),
                Value<String?> lastWrong = const Value.absent(),
                Value<int> stale = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
              }) => QstateTableCompanion.insert(
                id: id,
                pdfId: pdfId,
                fp: fp,
                qnum: qnum,
                lastQnum: lastQnum,
                favorite: favorite,
                difficult: difficult,
                marked: marked,
                note: note,
                timesWrong: timesWrong,
                timesCorrect: timesCorrect,
                timesSkipped: timesSkipped,
                inMistakes: inMistakes,
                inSkipped: inSkipped,
                lastResult: lastResult,
                lastSeen: lastSeen,
                lastWrong: lastWrong,
                stale: stale,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QstateTableTable, QstateRow>(table),
                  $$QstateTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pdfId = false}) {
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
                    if (pdfId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pdfId,
                        referencedTable: $$QstateTableTableReferences
                            ._pdfIdTable(db),
                        referencedColumn: $$QstateTableTableReferences
                            ._pdfIdTable(db)
                            .id,
                      ) as T;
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

typedef $$QstateTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QstateTableTable,
      QstateRow,
      $$QstateTableTableFilterComposer,
      $$QstateTableTableOrderingComposer,
      $$QstateTableTableAnnotationComposer,
      $$QstateTableTableCreateCompanionBuilder,
      $$QstateTableTableUpdateCompanionBuilder,
      (QstateRow, $$QstateTableTableReferences),
      QstateRow,
      PrefetchHooks Function({bool pdfId})
    >;
typedef $$ExamsTableTableCreateCompanionBuilder = ExamsTableCompanion Function({
  Value<int> id,
  Value<int?> pdfId,
  required String pdfName,
  required String mode,
  Value<String> kind,
  Value<String?> source,
  Value<String?> startedAt,
  required String finishedAt,
  required int nQuestions,
  required int correct,
  required int wrong,
  required int unanswered,
  required double score,
  Value<double> duration,
  Value<String?> config,
});
typedef $$ExamsTableTableUpdateCompanionBuilder = ExamsTableCompanion Function({
  Value<int> id,
  Value<int?> pdfId,
  Value<String> pdfName,
  Value<String> mode,
  Value<String> kind,
  Value<String?> source,
  Value<String?> startedAt,
  Value<String> finishedAt,
  Value<int> nQuestions,
  Value<int> correct,
  Value<int> wrong,
  Value<int> unanswered,
  Value<double> score,
  Value<double> duration,
  Value<String?> config,
});

final class $$ExamsTableTableReferences
    extends BaseReferences<_$AppDatabase, $ExamsTableTable, ExamsRow> {
  $$ExamsTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ExamAnswersTableTable, List<ExamAnswersRow>>
  _examAnswersTableRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.examAnswersTable,
    aliasName: 'exams__id__exam_answers__exam_id',
  );

  $$ExamAnswersTableTableProcessedTableManager get examAnswersTableRefs {
    final manager = $$ExamAnswersTableTableTableManager(
      $_db,
      $_db.examAnswersTable,
    ).filter((f) => f.examId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _examAnswersTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ExamsTableTableFilterComposer
    extends Composer<_$AppDatabase, $ExamsTableTable> {
  $$ExamsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pdfId => $composableBuilder(
    column: $table.pdfId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pdfName => $composableBuilder(
    column: $table.pdfName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nQuestions => $composableBuilder(
    column: $table.nQuestions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get correct => $composableBuilder(
    column: $table.correct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get wrong => $composableBuilder(
    column: $table.wrong,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unanswered => $composableBuilder(
    column: $table.unanswered,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get duration => $composableBuilder(
    column: $table.duration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get config => $composableBuilder(
    column: $table.config,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> examAnswersTableRefs(
    Expression<bool> Function($$ExamAnswersTableTableFilterComposer f) f,
  ) {
    final $$ExamAnswersTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.examAnswersTable,
      getReferencedColumn: (t) => t.examId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExamAnswersTableTableFilterComposer(
            $db: $db,
            $table: $db.examAnswersTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExamsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $ExamsTableTable> {
  $$ExamsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pdfId => $composableBuilder(
    column: $table.pdfId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pdfName => $composableBuilder(
    column: $table.pdfName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nQuestions => $composableBuilder(
    column: $table.nQuestions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get correct => $composableBuilder(
    column: $table.correct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get wrong => $composableBuilder(
    column: $table.wrong,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unanswered => $composableBuilder(
    column: $table.unanswered,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get duration => $composableBuilder(
    column: $table.duration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get config => $composableBuilder(
    column: $table.config,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExamsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExamsTableTable> {
  $$ExamsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get pdfId =>
      $composableBuilder(column: $table.pdfId, builder: (column) => column);

  GeneratedColumn<String> get pdfName =>
      $composableBuilder(column: $table.pdfName, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<String> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nQuestions => $composableBuilder(
    column: $table.nQuestions,
    builder: (column) => column,
  );

  GeneratedColumn<int> get correct =>
      $composableBuilder(column: $table.correct, builder: (column) => column);

  GeneratedColumn<int> get wrong =>
      $composableBuilder(column: $table.wrong, builder: (column) => column);

  GeneratedColumn<int> get unanswered => $composableBuilder(
    column: $table.unanswered,
    builder: (column) => column,
  );

  GeneratedColumn<double> get score =>
      $composableBuilder(column: $table.score, builder: (column) => column);

  GeneratedColumn<double> get duration =>
      $composableBuilder(column: $table.duration, builder: (column) => column);

  GeneratedColumn<String> get config =>
      $composableBuilder(column: $table.config, builder: (column) => column);

  Expression<T> examAnswersTableRefs<T extends Object>(
    Expression<T> Function($$ExamAnswersTableTableAnnotationComposer a) f,
  ) {
    final $$ExamAnswersTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.examAnswersTable,
      getReferencedColumn: (t) => t.examId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExamAnswersTableTableAnnotationComposer(
            $db: $db,
            $table: $db.examAnswersTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExamsTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExamsTableTable,
          ExamsRow,
          $$ExamsTableTableFilterComposer,
          $$ExamsTableTableOrderingComposer,
          $$ExamsTableTableAnnotationComposer,
          $$ExamsTableTableCreateCompanionBuilder,
          $$ExamsTableTableUpdateCompanionBuilder,
          (ExamsRow, $$ExamsTableTableReferences),
          ExamsRow,
          PrefetchHooks Function({bool examAnswersTableRefs})
        > {
  $$ExamsTableTableTableManager(_$AppDatabase db, $ExamsTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> pdfId = const Value.absent(),
                Value<String> pdfName = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> source = const Value.absent(),
                Value<String?> startedAt = const Value.absent(),
                Value<String> finishedAt = const Value.absent(),
                Value<int> nQuestions = const Value.absent(),
                Value<int> correct = const Value.absent(),
                Value<int> wrong = const Value.absent(),
                Value<int> unanswered = const Value.absent(),
                Value<double> score = const Value.absent(),
                Value<double> duration = const Value.absent(),
                Value<String?> config = const Value.absent(),
              }) => ExamsTableCompanion(
                id: id,
                pdfId: pdfId,
                pdfName: pdfName,
                mode: mode,
                kind: kind,
                source: source,
                startedAt: startedAt,
                finishedAt: finishedAt,
                nQuestions: nQuestions,
                correct: correct,
                wrong: wrong,
                unanswered: unanswered,
                score: score,
                duration: duration,
                config: config,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> pdfId = const Value.absent(),
                required String pdfName,
                required String mode,
                Value<String> kind = const Value.absent(),
                Value<String?> source = const Value.absent(),
                Value<String?> startedAt = const Value.absent(),
                required String finishedAt,
                required int nQuestions,
                required int correct,
                required int wrong,
                required int unanswered,
                required double score,
                Value<double> duration = const Value.absent(),
                Value<String?> config = const Value.absent(),
              }) => ExamsTableCompanion.insert(
                id: id,
                pdfId: pdfId,
                pdfName: pdfName,
                mode: mode,
                kind: kind,
                source: source,
                startedAt: startedAt,
                finishedAt: finishedAt,
                nQuestions: nQuestions,
                correct: correct,
                wrong: wrong,
                unanswered: unanswered,
                score: score,
                duration: duration,
                config: config,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExamsTableTable, ExamsRow>(table),
                  $$ExamsTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({examAnswersTableRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (examAnswersTableRefs) db.examAnswersTable,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (examAnswersTableRefs)
                    await $_getPrefetchedDataByColumns<
                      ExamsRow,
                      $ExamsTableTable,
                      ExamAnswersRow,
                      $ExamAnswersTableTable
                    >(
                      currentTable: table,
                      referencedTable: $$ExamsTableTableReferences
                          ._examAnswersTableRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ExamsTableTableReferences(
                            db,
                            table,
                            p0,
                          ).examAnswersTableRefs,
                      currentColumn: 'id',
                      referencedColumn: 'exam_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ExamsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExamsTableTable,
      ExamsRow,
      $$ExamsTableTableFilterComposer,
      $$ExamsTableTableOrderingComposer,
      $$ExamsTableTableAnnotationComposer,
      $$ExamsTableTableCreateCompanionBuilder,
      $$ExamsTableTableUpdateCompanionBuilder,
      (ExamsRow, $$ExamsTableTableReferences),
      ExamsRow,
      PrefetchHooks Function({bool examAnswersTableRefs})
    >;
typedef $$ExamAnswersTableTableCreateCompanionBuilder =
    ExamAnswersTableCompanion Function({
      required int examId,
      required int pos,
      required int qnum,
      Value<String?> fp,
      Value<int?> chosen,
      Value<int> correct,
      Value<int> flagged,
      Value<String?> optOrder,
      Value<int> rowid,
    });
typedef $$ExamAnswersTableTableUpdateCompanionBuilder =
    ExamAnswersTableCompanion Function({
      Value<int> examId,
      Value<int> pos,
      Value<int> qnum,
      Value<String?> fp,
      Value<int?> chosen,
      Value<int> correct,
      Value<int> flagged,
      Value<String?> optOrder,
      Value<int> rowid,
    });

final class $$ExamAnswersTableTableReferences
    extends
        BaseReferences<_$AppDatabase, $ExamAnswersTableTable, ExamAnswersRow> {
  $$ExamAnswersTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ExamsTableTable _examIdTable(_$AppDatabase db) =>
      db.examsTable.createAlias('exam_answers__exam_id__exams__id');

  $$ExamsTableTableProcessedTableManager get examId {
    final $_column = $_itemColumn<int>('exam_id')!;

    final manager = $$ExamsTableTableTableManager(
      $_db,
      $_db.examsTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_examIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ExamAnswersTableTableFilterComposer
    extends Composer<_$AppDatabase, $ExamAnswersTableTable> {
  $$ExamAnswersTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get pos => $composableBuilder(
    column: $table.pos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get qnum => $composableBuilder(
    column: $table.qnum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fp => $composableBuilder(
    column: $table.fp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chosen => $composableBuilder(
    column: $table.chosen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get correct => $composableBuilder(
    column: $table.correct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get flagged => $composableBuilder(
    column: $table.flagged,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get optOrder => $composableBuilder(
    column: $table.optOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$ExamsTableTableFilterComposer get examId {
    final $$ExamsTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.examId,
      referencedTable: $db.examsTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExamsTableTableFilterComposer(
            $db: $db,
            $table: $db.examsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExamAnswersTableTableOrderingComposer
    extends Composer<_$AppDatabase, $ExamAnswersTableTable> {
  $$ExamAnswersTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get pos => $composableBuilder(
    column: $table.pos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get qnum => $composableBuilder(
    column: $table.qnum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fp => $composableBuilder(
    column: $table.fp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chosen => $composableBuilder(
    column: $table.chosen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get correct => $composableBuilder(
    column: $table.correct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get flagged => $composableBuilder(
    column: $table.flagged,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get optOrder => $composableBuilder(
    column: $table.optOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExamsTableTableOrderingComposer get examId {
    final $$ExamsTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.examId,
      referencedTable: $db.examsTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExamsTableTableOrderingComposer(
            $db: $db,
            $table: $db.examsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExamAnswersTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExamAnswersTableTable> {
  $$ExamAnswersTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get pos =>
      $composableBuilder(column: $table.pos, builder: (column) => column);

  GeneratedColumn<int> get qnum =>
      $composableBuilder(column: $table.qnum, builder: (column) => column);

  GeneratedColumn<String> get fp =>
      $composableBuilder(column: $table.fp, builder: (column) => column);

  GeneratedColumn<int> get chosen =>
      $composableBuilder(column: $table.chosen, builder: (column) => column);

  GeneratedColumn<int> get correct =>
      $composableBuilder(column: $table.correct, builder: (column) => column);

  GeneratedColumn<int> get flagged =>
      $composableBuilder(column: $table.flagged, builder: (column) => column);

  GeneratedColumn<String> get optOrder =>
      $composableBuilder(column: $table.optOrder, builder: (column) => column);

  $$ExamsTableTableAnnotationComposer get examId {
    final $$ExamsTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.examId,
      referencedTable: $db.examsTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExamsTableTableAnnotationComposer(
            $db: $db,
            $table: $db.examsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExamAnswersTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExamAnswersTableTable,
          ExamAnswersRow,
          $$ExamAnswersTableTableFilterComposer,
          $$ExamAnswersTableTableOrderingComposer,
          $$ExamAnswersTableTableAnnotationComposer,
          $$ExamAnswersTableTableCreateCompanionBuilder,
          $$ExamAnswersTableTableUpdateCompanionBuilder,
          (ExamAnswersRow, $$ExamAnswersTableTableReferences),
          ExamAnswersRow,
          PrefetchHooks Function({bool examId})
        > {
  $$ExamAnswersTableTableTableManager(
    _$AppDatabase db,
    $ExamAnswersTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamAnswersTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamAnswersTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamAnswersTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> examId = const Value.absent(),
                Value<int> pos = const Value.absent(),
                Value<int> qnum = const Value.absent(),
                Value<String?> fp = const Value.absent(),
                Value<int?> chosen = const Value.absent(),
                Value<int> correct = const Value.absent(),
                Value<int> flagged = const Value.absent(),
                Value<String?> optOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExamAnswersTableCompanion(
                examId: examId,
                pos: pos,
                qnum: qnum,
                fp: fp,
                chosen: chosen,
                correct: correct,
                flagged: flagged,
                optOrder: optOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int examId,
                required int pos,
                required int qnum,
                Value<String?> fp = const Value.absent(),
                Value<int?> chosen = const Value.absent(),
                Value<int> correct = const Value.absent(),
                Value<int> flagged = const Value.absent(),
                Value<String?> optOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExamAnswersTableCompanion.insert(
                examId: examId,
                pos: pos,
                qnum: qnum,
                fp: fp,
                chosen: chosen,
                correct: correct,
                flagged: flagged,
                optOrder: optOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExamAnswersTableTable, ExamAnswersRow>(table),
                  $$ExamAnswersTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({examId = false}) {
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
                    if (examId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.examId,
                        referencedTable: $$ExamAnswersTableTableReferences
                            ._examIdTable(db),
                        referencedColumn: $$ExamAnswersTableTableReferences
                            ._examIdTable(db)
                            .id,
                      ) as T;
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

typedef $$ExamAnswersTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExamAnswersTableTable,
      ExamAnswersRow,
      $$ExamAnswersTableTableFilterComposer,
      $$ExamAnswersTableTableOrderingComposer,
      $$ExamAnswersTableTableAnnotationComposer,
      $$ExamAnswersTableTableCreateCompanionBuilder,
      $$ExamAnswersTableTableUpdateCompanionBuilder,
      (ExamAnswersRow, $$ExamAnswersTableTableReferences),
      ExamAnswersRow,
      PrefetchHooks Function({bool examId})
    >;
typedef $$SessionStateTableTableCreateCompanionBuilder =
    SessionStateTableCompanion Function({
      Value<int> id,
      required String data,
      required String updatedAt,
    });
typedef $$SessionStateTableTableUpdateCompanionBuilder =
    SessionStateTableCompanion Function({
      Value<int> id,
      Value<String> data,
      Value<String> updatedAt,
    });

class $$SessionStateTableTableFilterComposer
    extends Composer<_$AppDatabase, $SessionStateTableTable> {
  $$SessionStateTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionStateTableTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionStateTableTable> {
  $$SessionStateTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionStateTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionStateTableTable> {
  $$SessionStateTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SessionStateTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionStateTableTable,
          SessionStateRow,
          $$SessionStateTableTableFilterComposer,
          $$SessionStateTableTableOrderingComposer,
          $$SessionStateTableTableAnnotationComposer,
          $$SessionStateTableTableCreateCompanionBuilder,
          $$SessionStateTableTableUpdateCompanionBuilder,
          (
            SessionStateRow,
            BaseReferences<
              _$AppDatabase,
              $SessionStateTableTable,
              SessionStateRow
            >,
          ),
          SessionStateRow,
          PrefetchHooks Function()
        > {
  $$SessionStateTableTableTableManager(
    _$AppDatabase db,
    $SessionStateTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionStateTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionStateTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionStateTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> data = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
              }) => SessionStateTableCompanion(
                id: id,
                data: data,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String data,
                required String updatedAt,
              }) => SessionStateTableCompanion.insert(
                id: id,
                data: data,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionStateTableTable, SessionStateRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SessionStateTableTable,
                    SessionStateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionStateTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionStateTableTable,
      SessionStateRow,
      $$SessionStateTableTableFilterComposer,
      $$SessionStateTableTableOrderingComposer,
      $$SessionStateTableTableAnnotationComposer,
      $$SessionStateTableTableCreateCompanionBuilder,
      $$SessionStateTableTableUpdateCompanionBuilder,
      (
        SessionStateRow,
        BaseReferences<_$AppDatabase, $SessionStateTableTable, SessionStateRow>,
      ),
      SessionStateRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SettingsTableTableTableManager get settingsTable =>
      $$SettingsTableTableTableManager(_db, _db.settingsTable);
  $$CategoriesTableTableTableManager get categoriesTable =>
      $$CategoriesTableTableTableManager(_db, _db.categoriesTable);
  $$PdfsTableTableTableManager get pdfsTable =>
      $$PdfsTableTableTableManager(_db, _db.pdfsTable);
  $$QstateTableTableTableManager get qstateTable =>
      $$QstateTableTableTableManager(_db, _db.qstateTable);
  $$ExamsTableTableTableManager get examsTable =>
      $$ExamsTableTableTableManager(_db, _db.examsTable);
  $$ExamAnswersTableTableTableManager get examAnswersTable =>
      $$ExamAnswersTableTableTableManager(_db, _db.examAnswersTable);
  $$SessionStateTableTableTableManager get sessionStateTable =>
      $$SessionStateTableTableTableManager(_db, _db.sessionStateTable);
}
