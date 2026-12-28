#pragma once

#include <Windows.h>
#include <flutter/binary_messenger.h>
#include <flutter/standard_method_codec.h>
#include <flutter/event_channel.h>
#include <flutter/event_stream_handler_functions.h>

#include <string>
#include <vector>

class SingleInstance
{
private:
  static LPCTSTR name;
  static LPCTSTR pipePrefix;

  static void sentEvent(
      std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> &&event);
  static std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>> onListen(
      const flutter::EncodableValue *args,
      std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> &&event);
  static std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>> onCancel(
      const flutter::EncodableValue *args);

public:
  static void Initialize(flutter::BinaryMessenger *messenger, const flutter::StandardMethodCodec *codec);

  static HANDLE SetMutex(const char* arguments);

  static std::wstring FormatScopedPipeName(const std::wstring &sidString, DWORD sessionId);
  static std::wstring BuildOwnerOnlyPipeSddl(const std::wstring &sidString);
  static bool GetCurrentUserPipeContext(
      std::wstring *pipeName,
      std::wstring *sidString,
      std::vector<BYTE> *userSidBuffer);
  static HANDLE CreateHardenedPipeServer(
      const std::wstring &pipeName,
      const std::wstring &sidString);
  static bool VerifyPipeServerOwner(HANDLE hPipe, PSID expectedUserSid);
  static bool VerifyPipeClientUser(HANDLE hPipe, PSID expectedUserSid);
};
