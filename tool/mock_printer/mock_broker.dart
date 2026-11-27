// A minimal MQTT 3.1.1 broker for development. Not part of the app.
//
// It is the network half of tool/mock_printer.dart: it accepts connections
// (with TLS when a security context is given), checks the user name and the
// access code like a Bambu Lab printer does, answers subscriptions and pings,
// and lets the caller publish messages to the subscribed clients and drop the
// connections. It does not route messages between clients, keep sessions or
// retain messages, and it delivers everything with QoS 0.
//
// With [MockBroker.strictSerial] set it behaves like the P1-series printer of a
// tester (diagnostic log of 27 November 2026): a subscription to anything other
// than device/<serial>/report, for example the wildcard device/+/report, closes
// the connection without a SUBACK, and messages to other request topics are
// ignored.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// MQTT control packet types.
const int _connect = 1;
const int _publish = 3;
const int _puback = 4;
const int _pubrec = 5;
const int _pubrel = 6;
const int _pubcomp = 7;
const int _subscribe = 8;
const int _unsubscribe = 10;
const int _pingreq = 12;
const int _disconnect = 14;

/// True when [topic] matches the subscription [filter] (`+` is one level,
/// `#` is the rest of the topic).
bool topicMatches(String filter, String topic) {
  final f = filter.split('/');
  final t = topic.split('/');
  for (var i = 0; i < f.length; i++) {
    if (f[i] == '#') return true;
    if (i >= t.length) return false;
    if (f[i] != '+' && f[i] != t[i]) return false;
  }
  return f.length == t.length;
}

/// The "remaining length" field of a packet header (1 to 4 bytes).
List<int> encodeRemainingLength(int length) {
  final bytes = <int>[];
  var value = length;
  do {
    var digit = value % 128;
    value ~/= 128;
    if (value > 0) digit |= 0x80;
    bytes.add(digit);
  } while (value > 0);
  return bytes;
}

/// A whole packet: the first byte, the remaining length and the body.
Uint8List buildPacket(int firstByte, List<int> body) {
  return Uint8List.fromList(
      [firstByte, ...encodeRemainingLength(body.length), ...body]);
}

/// A UTF-8 string with its two-byte length.
List<int> encodeString(String text) {
  final bytes = utf8.encode(text);
  return [bytes.length >> 8, bytes.length & 0xFF, ...bytes];
}

/// One packet taken from the byte stream.
class MqttPacket {
  MqttPacket(this.type, this.flags, this.body);

  final int type;
  final int flags;
  final Uint8List body;
}

/// Collects bytes as they arrive from the network and cuts them into packets.
/// A packet can arrive in pieces, and one chunk can hold several packets.
class PacketReader {
  final List<int> _buffer = [];

  void add(List<int> data) => _buffer.addAll(data);

  /// The next complete packet, or null when more bytes are needed. Throws a
  /// [FormatException] when the remaining length is malformed.
  MqttPacket? next() {
    if (_buffer.isEmpty) return null;
    var multiplier = 1;
    var remaining = 0;
    var index = 1;
    while (true) {
      if (index >= _buffer.length) return null;
      final byte = _buffer[index++];
      remaining += (byte & 0x7F) * multiplier;
      if ((byte & 0x80) == 0) break;
      multiplier *= 128;
      if (multiplier > 128 * 128 * 128) {
        throw const FormatException('Malformed remaining length');
      }
    }
    final total = index + remaining;
    if (_buffer.length < total) return null;
    final first = _buffer[0];
    final body = Uint8List.fromList(_buffer.sublist(index, total));
    _buffer.removeRange(0, total);
    return MqttPacket(first >> 4, first & 0x0F, body);
  }
}

class _BodyReader {
  _BodyReader(this._data);

  final Uint8List _data;
  int _pos = 0;

  bool get atEnd => _pos >= _data.length;

  int u8() {
    _need(1);
    return _data[_pos++];
  }

  int u16() {
    _need(2);
    final value = (_data[_pos] << 8) | _data[_pos + 1];
    _pos += 2;
    return value;
  }

  Uint8List bytes() {
    final length = u16();
    _need(length);
    final out = Uint8List.sublistView(_data, _pos, _pos + length);
    _pos += length;
    return out;
  }

  String string() => utf8.decode(bytes(), allowMalformed: true);

  Uint8List rest() {
    final out = Uint8List.sublistView(_data, _pos);
    _pos = _data.length;
    return out;
  }

  void _need(int count) {
    if (_pos + count > _data.length) {
      throw const FormatException('Packet too short');
    }
  }
}

class _Session {
  _Session(this.socket, this.id, this.remote);

  final Socket socket;
  final int id;
  final String remote;
  final PacketReader reader = PacketReader();
  final Set<String> filters = {};
  String clientId = '';
  bool connected = false;
  bool closed = false;
  DateTime lastSeen = DateTime.now();
  Timer? keepAliveTimer;

  String get label => connected ? '$remote ($clientId)' : remote;
}

class MockBroker {
  MockBroker({
    required this.accessCode,
    this.username = 'bblp',
    this.securityContext,
    this.log,
  });

  /// The password the clients must give (the printer's access code).
  String accessCode;
  final String username;

  /// When set, connections use TLS (the printer does, on port 8883).
  final SecurityContext? securityContext;
  final void Function(String message)? log;

  /// When set, only the exact topics of this serial number are accepted, like
  /// a P1-series printer does (see the comment at the top of the file).
  String? strictSerial;

  /// Called for every message a client publishes (for example the data
  /// request of the app).
  void Function(String topic, String payload)? onPublish;

  /// Called when a client has subscribed (after the acknowledgement was sent).
  void Function(List<String> filters)? onSubscribed;

  final List<_Session> _sessions = [];
  int _nextId = 1;
  int _port = 0;
  Future<void> Function()? _closeServer;
  StreamSubscription<Socket>? _serverSubscription;

  /// The port that was bound last (useful when 0 was asked for).
  int get port => _port;
  bool get isListening => _closeServer != null;
  int get clientCount => _sessions.where((s) => s.connected).length;

  /// Starts listening. [port] 0 lets the system choose a free port.
  Future<void> start({int port = 8883}) async {
    if (_closeServer != null) return;
    final Stream<Socket> connections;
    final context = securityContext;
    if (context != null) {
      final server =
          await SecureServerSocket.bind(InternetAddress.anyIPv4, port, context);
      _port = server.port;
      _closeServer = () async {
        await server.close();
      };
      connections = server;
    } else {
      final server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
      _port = server.port;
      _closeServer = () async {
        await server.close();
      };
      connections = server;
    }
    _serverSubscription = connections.listen(
      _accept,
      onError: (Object error) => log?.call('Listener error: $error'),
    );
  }

  /// Stops listening and closes all connections (a port nobody listens on
  /// refuses new connections, like a printer that is switched off but whose
  /// address still answers).
  Future<void> stop() async {
    final close = _closeServer;
    _closeServer = null;
    await _serverSubscription?.cancel();
    _serverSubscription = null;
    dropClients();
    if (close != null) await close();
  }

  /// Closes every connection without a word, like a lost Wi-Fi.
  void dropClients() {
    for (final session in List.of(_sessions)) {
      _finish(session, 'connection dropped by the mock');
    }
  }

  /// Sends a message to every subscribed client whose filter matches [topic].
  /// Returns how many clients got it.
  int publish(String topic, String payload) {
    final packet =
        buildPacket(0x30, [...encodeString(topic), ...utf8.encode(payload)]);
    var delivered = 0;
    for (final session in List.of(_sessions)) {
      if (!session.connected || session.closed) continue;
      if (session.filters.any((filter) => topicMatches(filter, topic))) {
        _send(session, packet);
        delivered++;
      }
    }
    return delivered;
  }

  void _accept(Socket socket) {
    var remote = 'client';
    try {
      remote = '${socket.remoteAddress.address}:${socket.remotePort}';
      socket.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {
      // The client may already be gone.
    }
    final session = _Session(socket, _nextId++, remote);
    _sessions.add(session);
    log?.call('$remote opened a connection'
        '${securityContext != null ? ' (TLS)' : ''}');
    socket.listen(
      (data) => _onData(session, data),
      onDone: () => _finish(session, 'connection closed by the client'),
      onError: (Object error) => _finish(session, 'connection error: $error'),
      cancelOnError: true,
    );
  }

  void _onData(_Session session, List<int> data) {
    session.lastSeen = DateTime.now();
    try {
      session.reader.add(data);
      while (!session.closed) {
        final packet = session.reader.next();
        if (packet == null) break;
        _handle(session, packet);
      }
    } on FormatException catch (e) {
      _finish(session, 'protocol error: ${e.message}');
    } catch (e) {
      _finish(session, 'error: $e');
    }
  }

  void _handle(_Session session, MqttPacket packet) {
    if (!session.connected && packet.type != _connect) {
      throw const FormatException('the first packet is not CONNECT');
    }
    final reader = _BodyReader(packet.body);
    switch (packet.type) {
      case _connect:
        _onConnect(session, reader);
      case _publish:
        _onPublish(session, packet.flags, reader);
      case _pubrel:
        final releasedId = reader.u16();
        _send(session, buildPacket(0x70, [releasedId >> 8, releasedId & 0xFF]));
      case _subscribe:
        _onSubscribe(session, reader);
      case _unsubscribe:
        final unsubscribeId = reader.u16();
        while (!reader.atEnd) {
          session.filters.remove(reader.string());
        }
        _send(session,
            buildPacket(0xB0, [unsubscribeId >> 8, unsubscribeId & 0xFF]));
      case _pingreq:
        _send(session, Uint8List.fromList([0xD0, 0x00]));
      case _disconnect:
        _finish(session, 'disconnected cleanly');
      case _puback || _pubrec || _pubcomp:
        break; // the mock never sends packets that need these
      default:
        throw FormatException('unsupported packet type ${packet.type}');
    }
  }

  void _onConnect(_Session session, _BodyReader reader) {
    if (session.connected) {
      throw const FormatException('a second CONNECT');
    }
    reader.string(); // protocol name: "MQTT", or "MQIsdp" in MQTT 3.1
    final level = reader.u8();
    final flags = reader.u8();
    final keepAlive = reader.u16();
    final clientId = reader.string();
    if ((flags & 0x04) != 0) {
      reader.string(); // will topic
      reader.bytes(); // will message
    }
    final user = (flags & 0x80) != 0 ? reader.string() : null;
    final password = (flags & 0x40) != 0 ? reader.string() : null;

    int returnCode = 0;
    String? refusal;
    if (level != 3 && level != 4) {
      returnCode = 1; // unacceptable protocol version
      refusal = 'unsupported protocol level $level';
    } else if (user != username || password != accessCode) {
      returnCode = 5; // not authorized, as the printer answers a wrong code
      refusal = 'wrong user name or access code '
          '(user "${user ?? ''}", code length ${password?.length ?? 0})';
    }

    final connack = Uint8List.fromList([0x20, 0x02, 0x00, returnCode]);
    if (returnCode != 0) {
      log?.call('${session.remote} refused: $refusal');
      _send(session, connack);
      session.closed = true;
      _sessions.remove(session);
      session.socket
          .flush()
          .catchError((_) {})
          .whenComplete(session.socket.destroy);
      return;
    }

    // A second connection with the same client id replaces the first one.
    for (final other in List.of(_sessions)) {
      if (!identical(other, session) &&
          other.connected &&
          other.clientId == clientId) {
        _finish(other, 'replaced by a new connection with the same client id');
      }
    }

    session.clientId = clientId;
    session.connected = true;
    _send(session, connack);
    log?.call('${session.label} connected, keep-alive $keepAlive s');
    if (keepAlive > 0) {
      session.keepAliveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        final limit = Duration(milliseconds: keepAlive * 1500);
        if (DateTime.now().difference(session.lastSeen) > limit) {
          _finish(session, 'keep-alive time exceeded');
        }
      });
    }
  }

  void _onPublish(_Session session, int flags, _BodyReader reader) {
    final qos = (flags >> 1) & 0x03;
    final topic = reader.string();
    final id = qos > 0 ? reader.u16() : 0;
    final payload = utf8.decode(reader.rest(), allowMalformed: true);
    if (qos == 1) {
      _send(session, buildPacket(0x40, [id >> 8, id & 0xFF]));
    } else if (qos == 2) {
      _send(session, buildPacket(0x50, [id >> 8, id & 0xFF]));
    }
    final serial = strictSerial;
    if (serial != null && topic != 'device/$serial/request') {
      log?.call('${session.label} published to $topic: ignored '
          '(P1-like, only device/$serial/request is read)');
      return;
    }
    onPublish?.call(topic, payload);
  }

  void _onSubscribe(_Session session, _BodyReader reader) {
    final id = reader.u16();
    final filters = <String>[];
    while (!reader.atEnd) {
      filters.add(reader.string());
      reader.u8(); // requested QoS; everything is delivered with QoS 0
    }
    final serial = strictSerial;
    if (serial != null) {
      final refused =
          filters.where((f) => f != 'device/$serial/report').toList();
      if (refused.isNotEmpty) {
        _finish(session, 'subscription to ${refused.join(', ')} refused: '
            'connection closed without SUBACK (P1-like, only '
            'device/$serial/report is allowed)');
        return;
      }
    }
    session.filters.addAll(filters);
    _send(session,
        buildPacket(0x90, [id >> 8, id & 0xFF, for (final _ in filters) 0]));
    log?.call('${session.label} subscribed to ${filters.join(', ')}');
    onSubscribed?.call(filters);
  }

  void _send(_Session session, List<int> bytes) {
    try {
      session.socket.add(bytes);
    } catch (_) {
      // The connection is gone; the close handler cleans up.
    }
  }

  void _finish(_Session session, String reason) {
    if (session.closed) return;
    session.closed = true;
    session.keepAliveTimer?.cancel();
    _sessions.remove(session);
    log?.call('${session.label}: $reason');
    session.socket.destroy();
  }
}
