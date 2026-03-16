import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';

void main() {
  runApp(const PosIntegrationApp());
}

class PosIntegrationApp extends StatelessWidget {
  const PosIntegrationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POS Protocollo 37 - Vittoria',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const PosScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  // Parametri esatti ricavati dal log Windows
  final TextEditingController _ipController = TextEditingController(text: "192.168.1.39");
  final TextEditingController _portController = TextEditingController(text: "9900");
  final TextEditingController _tidController = TextEditingController(text: "098003550"); // 9 cifre (TID + 0)
  final TextEditingController _amountController = TextEditingController();

  String _statusMessage = "Pronto";
  bool _isLoading = false;

  static const int STX = 0x02;
  static const int ETX = 0x03;

  Future<void> sendToPos() async {
    if (_amountController.text.isEmpty) {
      setState(() => _statusMessage = "Inserisci un importo valido.");
      return;
    }

    if (_tidController.text.length < 8) {
      setState(() => _statusMessage = "Il Terminal ID deve essere di 8 o 9 cifre!");
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = "Connessione in corso a ${_ipController.text}...";
    });

    Socket? socket;

    try {
      socket = await Socket.connect(
        _ipController.text,
        int.parse(_portController.text),
        timeout: const Duration(seconds: 5),
      );

      // 1. Formattazione Importo (es. 1.00 -> 00000100)
      double amountDouble = double.parse(_amountController.text.replaceAll(',', '.'));
      String amountCents = (amountDouble * 100).toInt().toString().padLeft(8, '0');

      // 2. IL SEGRETO DELLA LUNGHEZZA ESATTA (30 byte dopo la 'P')
      String tid = _tidController.text.trim(); // "098003550" (9 caratteri)
      if (tid.length == 8) tid += "0"; // Assicuriamoci che sia 9

      String command = "P";

      // Questa è la chiave! L'importo è schiacciato tra 13 zeri prima e 9 zeri dopo!
      String paddingPrima = "0000000000000"; // 13 zeri
      String paddingDopo  = "000000000";     // 9 zeri

      // Costruiamo la stringa esatta: TID(9) + P(1) + Zeri(13) + Importo(8) + Zeri(9) = 40 chars
      String payloadStr = "$tid$command$paddingPrima$amountCents$paddingDopo";

      // 3. Creazione del pacchetto byte
      List<int> packet = [STX];
      packet.addAll(payloadStr.codeUnits);
      packet.add(ETX);

      // Calcolo LRC (XOR)
      int lrc = 0;
      for (int i = 1; i < packet.length; i++) {
        lrc ^= packet[i];
      }
      packet.add(lrc);

      String hexDump = packet.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
      debugPrint("TX AL POS: $hexDump");

      // 4. Ascolto della risposta
      socket.listen(
            (Uint8List data) {
          String rxHex = data.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
          debugPrint("RX DAL POS: $rxHex");
          _handlePosResponse(data, socket);
        },
        onError: (error) {
          setState(() {
            _statusMessage = "Errore di comunicazione: $error";
            _isLoading = false;
          });
          socket?.destroy();
        },
      );

      // 5. Invio diretto al POS
      socket.add(packet);
      await socket.flush();

    } catch (e) {
      setState(() {
        _statusMessage = "Impossibile collegarsi al POS. Controlla IP/Porta.";
        _isLoading = false;
      });
      socket?.destroy();
    }
  }

  void _handlePosResponse(Uint8List data, Socket? socket) {
    // A. Messaggi intermedi (es. OPERAZIONE IN CORSO) che iniziano con 0x01
    if (data.isNotEmpty && data[0] == 0x01) {
      if(data.length > 2) {
        // Rimuoviamo il primo (0x01) e l'ultimo byte (0x04 di solito)
        String displayMsg = String.fromCharCodes(data.sublist(1, data.length - 1));
        setState(() => _statusMessage = displayMsg);
      }
      return;
    }

    // B. Risultato finale (tra STX e ETX)
    if (data.contains(STX) && data.contains(ETX)) {
      int stxIndex = data.indexOf(STX);
      int etxIndex = data.indexOf(ETX);

      if (etxIndex > stxIndex) {
        List<int> responsePayload = data.sublist(stxIndex + 1, etxIndex);
        String responseStr = String.fromCharCodes(responsePayload);

        // La E indica il blocco dell'esito
        if (responseStr.contains('E')) {
          // CLI00 significa Approvata.
          if (responseStr.contains('CLI00')) {
            setState(() {
              _statusMessage = "Transazione Approvata con Successo!";
              _isLoading = false;
            });
          } else {
            setState(() {
              _statusMessage = "Transazione Negata o Annullata.";
              _isLoading = false;
            });
          }
        }
        socket?.destroy();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cassa POS - Prova Finale'), backgroundColor: Colors.blueAccent, foregroundColor: Colors.white),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: TextField(controller: _ipController, decoration: const InputDecoration(labelText: 'IP', border: OutlineInputBorder()))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _portController, decoration: const InputDecoration(labelText: 'Porta', border: OutlineInputBorder()))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tidController,
              decoration: const InputDecoration(labelText: 'Terminal ID (9 cifre)', border: OutlineInputBorder()),
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _amountController,
              decoration: const InputDecoration(labelText: 'Importo (es. 1.00)', border: OutlineInputBorder()),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : sendToPos,
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(20), backgroundColor: Colors.green, foregroundColor: Colors.white),
              child: _isLoading
                  ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                  : const Text('INVIA IMPORTO', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 30),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(8)),
              child: Text(_statusMessage, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}