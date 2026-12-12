// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'receipt_hive_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ReceiptHiveModelAdapter extends TypeAdapter<ReceiptHiveModel> {
  @override
  final typeId = 0;

  @override
  ReceiptHiveModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ReceiptHiveModel(
      id: fields[0] as String,
      title: fields[1] as String,
      purchaseDate: fields[2] as DateTime,
      warrantyMonths: (fields[3] as num).toInt(),
      imagePath: fields[4] as String?,
      notes: fields[5] as String?,
      storeName: fields[6] as String?,
      categoryKey: fields[7] as String?,
      amount: (fields[8] as num?)?.toDouble(),
      currency: fields[9] as String?,
      serialNumber: fields[10] as String?,
      extractedOcrText: fields[11] as String?,
      createdAt: fields[12] as DateTime?,
      updatedAt: fields[13] as DateTime?,
      attachmentPaths: (fields[14] as List?)?.cast<String>(),
    );
  }

  @override
  void write(BinaryWriter writer, ReceiptHiveModel obj) {
    writer
      ..writeByte(15)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.purchaseDate)
      ..writeByte(3)
      ..write(obj.warrantyMonths)
      ..writeByte(4)
      ..write(obj.imagePath)
      ..writeByte(5)
      ..write(obj.notes)
      ..writeByte(6)
      ..write(obj.storeName)
      ..writeByte(7)
      ..write(obj.categoryKey)
      ..writeByte(8)
      ..write(obj.amount)
      ..writeByte(9)
      ..write(obj.currency)
      ..writeByte(10)
      ..write(obj.serialNumber)
      ..writeByte(11)
      ..write(obj.extractedOcrText)
      ..writeByte(12)
      ..write(obj.createdAt)
      ..writeByte(13)
      ..write(obj.updatedAt)
      ..writeByte(14)
      ..write(obj.attachmentPaths);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReceiptHiveModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
