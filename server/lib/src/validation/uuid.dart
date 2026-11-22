import 'package:uuid/uuid.dart';

// The first digit of the third group is the version.
bool isUuidV4(String id) => Uuid.isValidUUID(fromString: id) && id[14] == '4';
