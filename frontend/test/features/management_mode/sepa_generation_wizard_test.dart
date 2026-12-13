import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:green3neo/features/loaded_profile_manager.dart';
import 'package:green3neo/features/management_mode/sepa_management/sepa_generation_wizard.dart';
import 'package:green3neo/interface/backend_api/api/feature.dart';
import 'package:green3neo/interface/backend_api/api/profile_manager.dart';
import 'package:green3neo/interface/backend_api/api.dart' as backend_types;
import 'package:green3neo/interface/backend_api/frb_generated.dart'
    as backend_api;
import 'package:green3neo/interface/backend_api/user_profile.dart'
    as backend_types;
import 'package:green3neo/interface/database_api/api/models.dart';
import 'package:green3neo/interface/sepa_api/api.dart';
import 'package:green3neo/interface/sepa_api/frb_generated.dart' as sepa_api;
import 'package:green3neo/l10n/app_localizations.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBackendApi implements backend_api.RustLibApi {
  ProfileManager? savedProfile;
  Object? downloadDirectoryError;

  @override
  Future<String> crateApiPathsGetUserDownloadDir() async {
    if (downloadDirectoryError case final error?) {
      throw error;
    }
    return "/downloads";
  }

  @override
  Future<void> crateApiProfileManagerSaveProfileManager({
    required ProfileManager profile,
  }) async {
    savedProfile = profile;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSepaApi implements sepa_api.RustLibApi {
  bool validationResult = true;
  Object? generationError;
  String generatedContent = "<document />";
  MessageID? generatedMessageId;
  Creditor? generatedCreditor;
  List<Transaction>? generatedTransactions;
  final List<String> validatedCreditorNames = [];
  final List<String> validatedMessageIds = [];
  final List<String> validatedPurposes = [];

  @override
  Future<String> crateApiGenerationGenerateSepaDocument({
    required MessageID messageId,
    required DateTime collectionDateUtc,
    required Creditor creditor,
    required List<Transaction> transactions,
  }) async {
    generatedMessageId = messageId;
    generatedCreditor = creditor;
    generatedTransactions = transactions;
    if (generationError case final error?) {
      throw error;
    }
    return generatedContent;
  }

  @override
  Future<bool> crateApiValidationIsValidCreditorId({required String value}) =>
      Future.value(validationResult);

  @override
  Future<bool> crateApiValidationIsValidCreditorName({required String value}) =>
      Future.sync(() {
        validatedCreditorNames.add(value);
        return validationResult;
      });

  @override
  Future<bool> crateApiValidationIsValidIban({required String value}) =>
      Future.value(validationResult);

  @override
  Future<bool> crateApiValidationIsValidMessageId({required String value}) =>
      Future.sync(() {
        validatedMessageIds.add(value);
        return validationResult;
      });

  @override
  Future<bool> crateApiValidationIsValidPurpose({required String value}) =>
      Future.sync(() {
        validatedPurposes.add(value);
        return validationResult;
      });

  @override
  Future<String> crateApiTransliterationTransliterate({
    required String value,
    required String locale,
  }) async => value.replaceAll("é", "e").replaceAll("É", "E");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFilePickerPlatform extends FilePickerPlatform {
  Uri? result;
  String? fileName;
  Uint8List? bytes;
  String? initialDirectory;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    this.fileName = fileName;
    this.bytes = bytes;
    this.initialDirectory = initialDirectory;
    return result;
  }
}

late _FakeBackendApi _backendApi;
late _FakeSepaApi _sepaApi;
late _FakeFilePickerPlatform _filePickerPlatform;
late FilePickerPlatform _originalFilePickerPlatform;

void main() {
  setUp(() async {
    final getIt = GetIt.instance;
    await getIt.reset();

    _backendApi = _FakeBackendApi();
    _sepaApi = _FakeSepaApi();
    _filePickerPlatform = _FakeFilePickerPlatform();
    _originalFilePickerPlatform = FilePickerPlatform.instance;
    backend_api.RustLib.initMock(api: _backendApi);
    sepa_api.RustLib.initMock(api: _sepaApi);
    FilePickerPlatform.instance = _filePickerPlatform;

    getIt.registerLazySingletonAsync<LoadedProfileManager>(
      () async => LoadedProfileManager.create(
        userProfile: backend_types.UserProfile(
          creditor: const backend_types.Creditor(
            name: backend_types.Name(value: "Saved creditor"),
            id: backend_types.CreditorID(value: "SAVED-ID"),
            iban: backend_types.IBAN(value: "DE02120300000000202051"),
          ),
          features: {},
        ),
      ),
    );
    SepaGenerationWizardFactory().registerUnconditionally();

    addTearDown(() async {
      await getIt.reset();
      backend_api.RustLib.dispose();
      sepa_api.RustLib.dispose();
      FilePickerPlatform.instance = _originalFilePickerPlatform;
    });
  });

  testWidgets("prefill saved creditor details and reject failed validation", (
    tester,
  ) async {
    _sepaApi.validationResult = false;
    await _pumpWizard(tester, []);

    final values = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text)
        .toList();
    expect(values, [
      "",
      "Saved creditor",
      "DE02120300000000202051",
      "SAVED-ID",
      "",
      "",
    ]);

    await tester.tap(find.byType(ElevatedButton).last);
    await tester.pumpAndSettle();

    expect(_sepaApi.generatedCreditor, isNull);
    expect(_filePickerPlatform.fileName, isNull);
    expect(find.byType(SepaGenerationWizard), findsOneWidget);
  });

  testWidgets("show an error when SEPA document generation fails", (
    tester,
  ) async {
    _sepaApi.generationError = StateError("generation failed");
    await _pumpWizard(tester, [_member()]);
    await _enterValidForm(tester);

    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
    expect(_filePickerPlatform.fileName, isNull);
    expect(_sepaApi.generatedTransactions, hasLength(1));
  });

  testWidgets("skip generation when transformed form values are missing", (
    tester,
  ) async {
    await _pumpWizard(tester, [_member()]);
    await tester.enterText(find.byType(EditableText).last, "12.34");

    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();

    expect(_sepaApi.generatedCreditor, isNull);
    expect(_filePickerPlatform.fileName, isNull);
    expect(find.byType(SepaGenerationWizard), findsOneWidget);
  });

  testWidgets("save generated SEPA output and persist the creditor", (
    tester,
  ) async {
    _filePickerPlatform.result = Uri.file("/downloads/sepaOutput.xml");
    final member = _member(
      accountholderPrename: "Account",
      accountholderSurname: "Holder",
    );
    await _pumpWizard(tester, [member]);
    await _enterValidForm(tester);

    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();

    expect(_filePickerPlatform.fileName, "sepaOutput.xml");
    expect(_filePickerPlatform.initialDirectory, "/downloads");
    expect(_filePickerPlatform.bytes, "<document />".codeUnits);
    expect(_sepaApi.generatedCreditor?.name.value, "New creditor");
    expect(_sepaApi.generatedCreditor?.id.value, "NEW-ID");
    expect(_sepaApi.generatedCreditor?.iban.value, "DE02120300000000202051");
    expect(
      _sepaApi.generatedTransactions!.single.debitor.name.value,
      "Account Holder",
    );
    expect(
      _sepaApi.generatedTransactions!.single.debitor.mandate.id.value,
      member.membershipId.toString(),
    );
    expect(
      _backendApi.savedProfile?.userProfile.creditor?.name.value,
      "New creditor",
    );
    expect(_backendApi.savedProfile?.userProfile.creditor?.id.value, "NEW-ID");
    expect(
      _backendApi.savedProfile?.userProfile.creditor?.iban.value,
      "DE02120300000000202051",
    );
    expect(find.text("Open wizard"), findsOneWidget);
  });

  testWidgets("shows transliteration preview and generates translated text", (
    tester,
  ) async {
    _filePickerPlatform.result = Uri.file("/downloads/sepaOutput.xml");
    await _pumpWizard(tester, [_member()]);
    await _enterValidForm(
      tester,
      messageId: "cafÉ-message",
      creditorName: "Café",
      purpose: "Café contribution",
    );
    await tester.pumpAndSettle();

    expect(find.text("Transformed output: Cafe"), findsOneWidget);
    expect(find.text("Transformed output: Cafe contribution"), findsOneWidget);
    expect(find.text("Transformed output: cafE-message"), findsOneWidget);

    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();

    expect(_sepaApi.validatedMessageIds, contains("cafE-message"));
    expect(_sepaApi.validatedCreditorNames, contains("Cafe"));
    expect(_sepaApi.validatedPurposes, contains("Cafe contribution"));
    expect(_sepaApi.generatedMessageId?.value, "cafE-message");
    expect(_sepaApi.generatedCreditor?.name.value, "Cafe");
    expect(
      _sepaApi.generatedTransactions?.single.purpose.value,
      "Cafe contribution",
    );
    expect(_backendApi.savedProfile?.userProfile.creditor?.name.value, "Café");
  });

  testWidgets("handle a download directory lookup failure", (tester) async {
    _backendApi.downloadDirectoryError = StateError("directory unavailable");
    await _pumpWizard(tester, [_member()]);
    await _enterValidForm(tester);

    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();

    expect(_filePickerPlatform.fileName, isNull);
    expect(_backendApi.savedProfile, isNull);
    expect(find.byType(SepaGenerationWizard), findsOneWidget);
  });

  testWidgets("skip profile persistence when save dialog is cancelled", (
    tester,
  ) async {
    await _pumpWizard(tester, [_member()]);
    await _enterValidForm(tester);

    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();

    expect(_filePickerPlatform.fileName, "sepaOutput.xml");
    expect(_backendApi.savedProfile, isNull);
    expect(find.byType(SepaGenerationWizard), findsOneWidget);
  });
}

Future<void> _pumpWizard(WidgetTester tester, List<Member> members) async {
  final wizard = GetIt.instance<SepaGenerationWizard>(param1: members);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          Localizer.instance.init(context);
          return Scaffold(
            body: ElevatedButton(
              onPressed: () {
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => wizard));
              },
              child: const Text("Open wizard"),
            ),
          );
        },
      ),
    ),
  );
  await tester.tap(find.text("Open wizard"));
  await tester.pumpAndSettle();
}

Future<void> _enterValidForm(
  WidgetTester tester, {
  String messageId = "message-123",
  String creditorName = "New creditor",
  String purpose = "Annual contribution",
}) async {
  final values = [
    messageId,
    creditorName,
    "DE02120300000000202051",
    "NEW-ID",
    purpose,
    "12.34",
  ];
  final fields = find.byType(EditableText);
  for (var index = 0; index < values.length; index++) {
    await tester.enterText(fields.at(index), values[index]);
  }
}

Member _member({String? accountholderPrename, String? accountholderSurname}) {
  return Member(
    membershipId: 123,
    prename: "First",
    surname: "Last",
    isMale: true,
    street: "Street",
    houseNumber: "1",
    zipCode: "12345",
    city: "City",
    isActive: true,
    isFoundingMember: false,
    isHonoraryMember: false,
    isContributionfree: false,
    accountholderPrename: accountholderPrename,
    accountholderSurname: accountholderSurname,
    iban: "DE02120300000000202051",
    bic: "BYLADEM1001",
    hasGauEhrenzeichen: false,
    isEhrenschriftfuehrer: false,
    isEhrenvorstand: false,
    isMemberOfBoard: false,
  );
}
