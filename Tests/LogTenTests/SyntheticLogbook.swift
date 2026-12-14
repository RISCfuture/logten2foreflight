import CoreData
import Foundation
import LogTen

/// A throwaway LogTen Pro store built from the managed object model of the
/// installed LogTen Pro app, holding made-up records.
///
/// The store starts with the customization properties the reader requires;
/// tests add aircraft and flights, then call ``read()``.
@MainActor
final class SyntheticLogbook {
  nonisolated static let modelURL = URL.applicationDirectory.appending(
    path: "LogTen.app/Contents/Resources/CNLogBookDocument.momd"
  )

  nonisolated static var isAvailable: Bool {
    FileManager.default.fileExists(atPath: modelURL.path(percentEncoded: false))
  }

  private static let flightDate = Date(timeIntervalSince1970: 1_577_836_800)

  private let directory: URL
  private let model: NSManagedObjectModel
  private let context: NSManagedObjectContext

  private lazy var airplaneCategory = insert(
    "LogTenCustomizationProperty",
    ["logTenProperty_key": "flight_category1", "logTenCustomizationProperty_title": "Airplane"]
  )

  private var storeURL: URL { directory.appending(path: "LogTenCoreDataStore.sql") }

  init() throws {
    directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    guard let model = NSManagedObjectModel(contentsOf: Self.modelURL) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    self.model = model
    let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
    context = NSManagedObjectContext(.mainQueue)
    context.persistentStoreCoordinator = coordinator
    _ = try coordinator.addPersistentStore(type: .sqlite, at: storeURL)
    addRequiredCustomizationProperties()
  }

  /// Adds an aircraft. Pass `nil` for the tail number, or `false` for the
  /// flags, to leave that data out.
  @discardableResult
  func addAircraft(
    tailNumber: String?,
    hasType: Bool = true,
    typeHasCategory: Bool = true
  ) -> NSManagedObject {
    let aircraft = insert("Aircraft", ["aircraft_aircraftID": tailNumber])
    if hasType {
      aircraft.setValue(
        insert(
          "AircraftType",
          [
            "aircraftType_type": "C-172",
            "aircraftType_make": "Cessna",
            "aircraftType_model": "172",
            "aircraftType_category": typeHasCategory ? airplaneCategory : nil
          ]
        ),
        forKey: "aircraft_aircraftType"
      )
    }
    return aircraft
  }

  /// Adds a one-hour flight in the given aircraft. Pass `false` for `hasDate`
  /// to leave the date out.
  func addFlight(in aircraft: NSManagedObject, hasDate: Bool = true) {
    insert(
      "Flight",
      [
        "flight_aircraft": aircraft,
        "flight_flightDate": hasDate ? Self.flightDate : nil,
        "flight_totalTime": 60
      ]
    )
  }

  /// Saves the store and reads it back with the LogTen Pro reader.
  func read() async throws -> Logbook {
    try context.save()
    return try await Reader(storeURL: storeURL, modelURL: Self.modelURL).read()
  }

  private func addRequiredCustomizationProperties() {
    let titlesByKey = [
      "flight_customLanding1": "Night Full Stops",
      "flight_customNote1": "FAR 61.58",
      "flight_selectedCrewCustom1": "Safety Pilot",
      "flight_selectedCrewCustom2": "Examiner",
      "aircraftType_customAttribute1": "Type Code",
      "aircraftType_customAttribute2": "Sim Type",
      "aircraft_customAttribute1": "Diesel Engine"
    ]
    for (key, title) in titlesByKey {
      insert(
        "LogTenCustomizationProperty",
        ["logTenProperty_key": key, "logTenCustomizationProperty_title": title]
      )
    }
  }

  @discardableResult
  private func insert(_ entityName: String, _ values: [String: Any?]) -> NSManagedObject {
    let object = NSManagedObject(entity: model.entitiesByName[entityName]!, insertInto: context)
    for (key, value) in values { object.setValue(value, forKey: key) }
    return object
  }

  isolated deinit {
    try? FileManager.default.removeItem(at: directory)
  }
}
