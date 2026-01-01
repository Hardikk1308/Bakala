class Store {
  final int id;
  final String name;
  final String phone;
  final bool freeDelivery;
  final String image;
  final bool isOpen;
  final int governorateId;
  final int areaId;
  final int blockId;
  final String createdAt;
  final String updatedAt;
  final Governorate governorate;
  final Area area;
  final Block block;

  Store({
    required this.id,
    required this.name,
    required this.phone,
    required this.freeDelivery,
    required this.image,
    required this.isOpen,
    required this.governorateId,
    required this.areaId,
    required this.blockId,
    required this.createdAt,
    required this.updatedAt,
    required this.governorate,
    required this.area,
    required this.block,
  });

  factory Store.fromJson(Map<String, dynamic> json) {
    return Store(
      id: json['id'],
      name: json['name'],
      phone: json['phone'],
      freeDelivery: json['freeDelivery'],
      image: json['image'],
      isOpen: json['isOpen'],
      governorateId: json['governorateId'],
      areaId: json['areaId'],
      blockId: json['blockId'],
      createdAt: json['createdAt'],
      updatedAt: json['updatedAt'],
      governorate: Governorate.fromJson(json['governorate']),
      area: Area.fromJson(json['area']),
      block: Block.fromJson(json['block']),
    );
  }
}

class Governorate {
  final int id;
  final String name;
  final int countrynewid;

  Governorate({
    required this.id,
    required this.name,
    required this.countrynewid,
  });

  factory Governorate.fromJson(Map<String, dynamic> json) {
    return Governorate(
      id: json['id'],
      name: json['name'],
      countrynewid: json['countrynewid'],
    );
  }
}

class Area {
  final int id;
  final String name;
  final int governorateId;

  Area({required this.id, required this.name, required this.governorateId});

  factory Area.fromJson(Map<String, dynamic> json) {
    return Area(
      id: json['id'],
      name: json['name'],
      governorateId: json['governorateId'],
    );
  }
}

class Block {
  final int id;
  final String name;
  final int areaId;

  Block({required this.id, required this.name, required this.areaId});

  factory Block.fromJson(Map<String, dynamic> json) {
    return Block(id: json['id'], name: json['name'], areaId: json['areaId']);
  }
}
