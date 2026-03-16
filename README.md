POS Protocol Tester (Flutter)

A Flutter application for testing banking POS terminals that communicate through a socket-based protocol (STX/ETX framed messages with LRC checksum).

The application allows developers and technicians to send payment requests to a POS terminal, monitor the raw protocol communication, and inspect terminal responses directly from the mobile interface and the console logs.

This tool is designed for development, debugging, and integration testing of POS systems.

Overview

The app connects to a POS terminal over TCP/IP and sends a formatted transaction request containing:

Terminal ID (TID)

Command type

Transaction amount

Protocol padding fields

The request is encapsulated in a binary packet structured with:

STX (Start of Text)

Payload

ETX (End of Text)

LRC checksum (XOR)

The POS response is then:

Parsed by the application

Displayed in the UI

Printed in hexadecimal format in the console for debugging.

Features

TCP/IP communication with POS terminals

Customizable IP address and port

Transaction request generation

Amount formatting in cents with fixed length

Automatic LRC checksum calculation

Real-time response parsing

Intermediate POS messages handling

Hexadecimal TX/RX packet logging

Simple UI for quick testing

Protocol Structure
Outgoing Packet

The request sent to the POS follows this structure:

STX + Payload + ETX + LRC
Control Characters
Byte	Description
0x02	STX (Start of Text)
0x03	ETX (End of Text)
Payload Format

The payload has a fixed structure of 40 characters:

TID (9) + Command (1) + Padding (13) + Amount (8) + Padding (9)

Example:

098003550P000000000000000000010000000000
Fields
Field	Length	Description
TID	9	Terminal ID
Command	1	Operation command (P for payment)
Padding	13	Reserved zeros
Amount	8	Transaction amount in cents
Padding	9	Reserved zeros
LRC Calculation

The Longitudinal Redundancy Check (LRC) is calculated using XOR across all bytes between STX and ETX.

Pseudo logic:

LRC = byte1 XOR byte2 XOR byte3 ... XOR byteN

The LRC byte is appended at the end of the packet.

Response Handling

The POS may return different types of messages.

1. Intermediate Messages

Messages starting with:

0x01

These usually contain status messages from the terminal, for example:

OPERAZIONE IN CORSO
INSERIRE CARTA

The application extracts the text and displays it in the UI.

2. Final Result Messages

Final responses are framed between:

STX ... ETX

The application parses the payload and checks for the result block (E).

Example logic:

Code	Meaning
CLI00	Transaction approved
Other values	Transaction denied or cancelled
User Interface

The UI provides a simple testing interface including:

POS IP address

POS Port

Terminal ID

Transaction amount

Send transaction button

Status display

The interface updates in real time as the POS sends messages.

Console Debugging

All protocol communication is logged to the console as hexadecimal dumps.

Example:

TX AL POS:
02 30 39 38 30 30 33 35 35 30 50 ...

RX DAL POS:
02 45 43 4C 49 30 30 ...

This makes it easier to debug low-level protocol communication.

Requirements

Flutter SDK

A POS terminal accessible via TCP/IP

Network connectivity between the device and the POS

Running the Project

Clone the repository:

git clone https://github.com/your-repo/pos-protocol-tester.git

Install dependencies:

flutter pub get

Run the application:

flutter run
Use Cases

This tool can be used for:

POS protocol testing

Integration debugging

Payment terminal diagnostics

Development of POS integrations

Reverse engineering protocol behaviors

Disclaimer

This project is intended only for development and testing purposes.

It should not be used for real financial transactions in production environments.