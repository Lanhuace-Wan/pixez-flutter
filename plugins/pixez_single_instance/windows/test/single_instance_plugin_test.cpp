// Windows verification tests for SingleInstance named pipe scoping and ACLs.
//
// Build on Windows (from Visual Studio Developer Command Prompt or CMake with
// Flutter Windows SDK headers on the include path):
//   cl /std:c++20 /W4 /WX /EHsc /DUNICODE /D_UNICODE /DNOMINMAX ^
//      /I<flutter_ephemeral_include> /I<flutter_wrapper_include> ^
//      /Iplugins/pixez_single_instance/windows ^
//      plugins/pixez_single_instance/windows/test/single_instance_plugin_test.cpp ^
//      plugins/pixez_single_instance/windows/single_instance_plugin.cpp ^
//      advapi32.lib kernel32.lib

#include "single_instance_plugin.h"

#include <sddl.h>

#include <cassert>
#include <cstdio>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

namespace {

void TestScopedPipeNameAndSddlFormatting() {
  const std::wstring sampleSid = L"S-1-5-21-3623811015-3361044348-30300820-1013";
  const std::wstring pipeName = SingleInstance::FormatScopedPipeName(sampleSid, 2);
  assert(pipeName == L"\\\\.\\pipe\\pixez-S-1-5-21-3623811015-3361044348-30300820-1013-2");

  // Fail closed on empty or malformed SID strings.
  assert(SingleInstance::FormatScopedPipeName(L"", 1).empty());
  assert(SingleInstance::FormatScopedPipeName(L"S-1-5\\..\\evil", 1).empty());

  const std::wstring sddl = SingleInstance::BuildOwnerOnlyPipeSddl(sampleSid);
  assert(sddl == L"O:S-1-5-21-3623811015-3361044348-30300820-1013"
                 L"D:P(A;;GA;;;S-1-5-21-3623811015-3361044348-30300820-1013)");
  assert(SingleInstance::BuildOwnerOnlyPipeSddl(L"").empty());
  assert(SingleInstance::BuildOwnerOnlyPipeSddl(L"S-1-5;evil").empty());
}

void TestHardenedPipeRoundTripAndIsolation() {
  std::wstring scopedPipeName;
  std::wstring currentSidString;
  std::vector<BYTE> currentSidBuffer;
  assert(SingleInstance::GetCurrentUserPipeContext(
      &scopedPipeName, &currentSidString, &currentSidBuffer));
  assert(!scopedPipeName.empty());
  assert(!currentSidString.empty());
  assert(!currentSidBuffer.empty());

  // Use a unique test suffix derived from the scoped pipe name so we do not
  // collide with a running PixEz instance during test execution.
  const std::wstring testPipeName = scopedPipeName + L"-test";

  // Pre-create a decoy pipe at the legacy global path to verify it cannot
  // intercept or block delivery to the scoped pipe.
  HANDLE hLegacyDecoyPipe = CreateNamedPipeW(
      L"\\\\.\\pipe\\pixez",
      PIPE_ACCESS_INBOUND,
      PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT,
      1,
      0,
      0,
      NMPWAIT_USE_DEFAULT_WAIT,
      nullptr);

  HANDLE hServerPipe = SingleInstance::CreateHardenedPipeServer(testPipeName, currentSidString);
  assert(hServerPipe != INVALID_HANDLE_VALUE);

  // Creating a second instance with FILE_FLAG_FIRST_PIPE_INSTANCE must fail.
  HANDLE hDuplicatePipe = SingleInstance::CreateHardenedPipeServer(testPipeName, currentSidString);
  assert(hDuplicatePipe == INVALID_HANDLE_VALUE);

  const std::string expectedPayload = "pixiv://account/login?code=test-oauth-code\n";
  std::string receivedPayload;
  bool clientVerified = false;
  bool wrongSidRejected = false;

  // Build a different valid SID (World SID S-1-1-0) to verify negative checks.
  PSID worldSid = nullptr;
  assert(ConvertStringSidToSidW(L"S-1-1-0", &worldSid));

  std::thread serverThread([&]() {
    BOOL connected = ConnectNamedPipe(hServerPipe, nullptr);
    assert(connected || GetLastError() == ERROR_PIPE_CONNECTED);

    BYTE buffer[512] = {};
    DWORD bytesRead = 0;
    assert(ReadFile(hServerPipe, buffer, sizeof(buffer), &bytesRead, nullptr));
    receivedPayload.assign(reinterpret_cast<const char *>(buffer), bytesRead);

    clientVerified = SingleInstance::VerifyPipeClientUser(
        hServerPipe, reinterpret_cast<PSID>(currentSidBuffer.data()));
    wrongSidRejected = !SingleInstance::VerifyPipeClientUser(hServerPipe, worldSid);

    DisconnectNamedPipe(hServerPipe);
  });

  assert(WaitNamedPipeW(testPipeName.c_str(), 5000));
  HANDLE hClientPipe = CreateFileW(
      testPipeName.c_str(),
      GENERIC_WRITE | READ_CONTROL,
      0,
      nullptr,
      OPEN_EXISTING,
      SECURITY_SQOS_PRESENT | SECURITY_IDENTIFICATION,
      nullptr);
  assert(hClientPipe != INVALID_HANDLE_VALUE);

  assert(SingleInstance::VerifyPipeServerOwner(
      hClientPipe, reinterpret_cast<PSID>(currentSidBuffer.data())));
  assert(!SingleInstance::VerifyPipeServerOwner(hClientPipe, worldSid));

  DWORD bytesWritten = 0;
  assert(WriteFile(
      hClientPipe,
      expectedPayload.data(),
      static_cast<DWORD>(expectedPayload.size()),
      &bytesWritten,
      nullptr));
  assert(bytesWritten == expectedPayload.size());
  CloseHandle(hClientPipe);

  serverThread.join();
  CloseHandle(hServerPipe);
  LocalFree(worldSid);
  if (hLegacyDecoyPipe != INVALID_HANDLE_VALUE) {
    CloseHandle(hLegacyDecoyPipe);
  }

  assert(receivedPayload == expectedPayload);
  assert(clientVerified);
  assert(wrongSidRejected);
}

}  // namespace

int main() {
  TestScopedPipeNameAndSddlFormatting();
  TestHardenedPipeRoundTripAndIsolation();
  std::printf("All Windows SingleInstance pipe security tests passed.\n");
  return 0;
}
