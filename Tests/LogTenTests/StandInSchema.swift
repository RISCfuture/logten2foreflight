import CoreData
import Foundation
import ObjectiveC

/// A managed object model generated from the `@NSManaged` properties of the
/// reader's Core Data classes, standing in for LogTen Pro's own model on
/// machines without LogTen Pro.
///
/// It holds the entities the reader fetches and every entity reachable from
/// them through to-one relationships.
enum StandInSchema {
  private static let fetchedClassNames = [
    "CNFlight", "CNAircraft", "CNPerson", "CNLogTenCustomizationProperty"
  ]

  /// Writes the model to `url` as a compiled `.mom` file.
  static func write(to url: URL) throws {
    try NSKeyedArchiver.archivedData(withRootObject: model(), requiringSecureCoding: true)
      .write(to: url)
  }

  private static func model() -> NSManagedObjectModel {
    var entitiesByClassName = [String: NSEntityDescription]()
    var relationshipDestinations = [(NSRelationshipDescription, String)]()
    var pendingClassNames = fetchedClassNames

    while let className = pendingClassNames.popLast() {
      guard entitiesByClassName[className] == nil else { continue }
      let entity = NSEntityDescription()
      entity.name = String(className.dropFirst(2))
      entity.managedObjectClassName = className
      entity.properties = managedProperties(of: className).map { name, type in
        switch type {
          case .attribute(let attributeType):
            return attribute(named: name, type: attributeType)
          case .relationship(let destinationClassName):
            let relationship = toOneRelationship(named: name)
            relationshipDestinations.append((relationship, destinationClassName))
            pendingClassNames.append(destinationClassName)
            return relationship
        }
      }
      entitiesByClassName[className] = entity
    }

    for (relationship, destinationClassName) in relationshipDestinations {
      unsafe relationship.destinationEntity = entitiesByClassName[destinationClassName]
    }
    let model = NSManagedObjectModel()
    model.entities = Array(entitiesByClassName.values)
    return model
  }

  private static func managedProperties(of className: String) -> [(String, PropertyType)] {
    guard let managedClass = NSClassFromString(className) else {
      preconditionFailure("No Objective-C class named \(className)")
    }
    var count: UInt32 = 0
    guard let properties = unsafe class_copyPropertyList(managedClass, &count) else { return [] }
    defer { unsafe free(properties) }

    return unsafe UnsafeBufferPointer(start: properties, count: Int(count)).map { property in
      let name = unsafe String(cString: property_getName(property))
      let attributes = unsafe property_getAttributes(property).map { unsafe String(cString: $0) }
      return (name, PropertyType(typeEncoding: attributes ?? ""))
    }
  }

  private static func attribute(
    named name: String,
    type: NSAttributeDescription.AttributeType
  ) -> NSAttributeDescription {
    let attribute = NSAttributeDescription()
    attribute.name = name
    attribute.type = type
    attribute.isOptional = true
    if type == .boolean { attribute.defaultValue = false }
    return attribute
  }

  private static func toOneRelationship(named name: String) -> NSRelationshipDescription {
    let relationship = NSRelationshipDescription()
    relationship.name = name
    relationship.minCount = 0
    relationship.maxCount = 1
    relationship.isOptional = true
    relationship.deleteRule = .nullifyDeleteRule
    return relationship
  }

  private enum PropertyType {
    case attribute(NSAttributeDescription.AttributeType)
    case relationship(destinationClassName: String)

    /// Reads an Objective-C property attribute string such as
    /// `T@"NSString",&,D,N`.
    init(typeEncoding: String) {
      let type = typeEncoding.prefix { $0 != "," }.dropFirst()
      switch type {
        case "B": self = .attribute(.boolean)
        case #"@"NSString""#: self = .attribute(.string)
        case #"@"NSDate""#: self = .attribute(.date)
        case #"@"NSNumber""#: self = .attribute(.double)
        case _ where type.hasPrefix(#"@"CN"#):
          self = .relationship(destinationClassName: String(type.dropFirst(2).dropLast()))
        default: preconditionFailure("Unsupported managed property type \(typeEncoding)")
      }
    }
  }
}
