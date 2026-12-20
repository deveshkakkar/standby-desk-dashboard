#!/usr/bin/env ruby

require "fileutils"
require "json"
require "digest"
require "securerandom"
require "xcodeproj"

# xcodeproj allocates random object IDs. The project is generated from sorted
# inputs, so stable IDs make a second generation byte-for-byte identical.
module StandbyStableUUIDs
  def hex(length = 16)
    @standby_uuid_counter ||= 0
    @standby_uuid_counter += 1
    Digest::SHA256.hexdigest("standby-xcodeproj-#{@standby_uuid_counter}")[0, length * 2]
  end
end
SecureRandom.singleton_class.prepend(StandbyStableUUIDs)

repository_root = File.expand_path("..", __dir__)
project_root = File.join(repository_root, "StandbyDeskDashboard")
project_path = File.join(project_root, "StandbyDeskDashboard.xcodeproj")

# Keep local signing and product identity stable when regenerating. CI and clean
# checkouts use the checked-in defaults; an existing project or environment can
# supply an owner's team and bundle identifiers without being committed.
existing_settings = {}
if File.directory?(project_path)
  existing_project = Xcodeproj::Project.open(project_path)
  existing_app = existing_project.targets.find { |target| target.name == "StandbyDeskDashboard" }
  existing_widget = existing_project.targets.find { |target| target.name == "StandbyDeskDashboardWidget" }
  existing_settings = {
    "DEVELOPMENT_TEAM" => existing_app&.build_configurations&.first&.build_settings&.fetch("DEVELOPMENT_TEAM", nil),
    "APP_BUNDLE_IDENTIFIER" => existing_app&.build_configurations&.first&.build_settings&.fetch("PRODUCT_BUNDLE_IDENTIFIER", nil),
    "WIDGET_BUNDLE_IDENTIFIER" => existing_widget&.build_configurations&.first&.build_settings&.fetch("PRODUCT_BUNDLE_IDENTIFIER", nil)
  }
end

existing_settings.transform_values! { |value| value.to_s.start_with?("$(") ? nil : value }

FileUtils.rm_rf(project_path)

generated_config_path = File.join(project_root, "Config", "Generated.xcconfig")
generated_values = {
  "SIGNING_TEAM" => ENV.fetch("DEVELOPMENT_TEAM", existing_settings["DEVELOPMENT_TEAM"] || ""),
  "APP_BUNDLE_IDENTIFIER" => ENV.fetch("APP_BUNDLE_IDENTIFIER", existing_settings["APP_BUNDLE_IDENTIFIER"] || "com.deveshkakkar.StandbyDeskDashboard"),
  "WIDGET_BUNDLE_IDENTIFIER" => ENV.fetch("WIDGET_BUNDLE_IDENTIFIER", existing_settings["WIDGET_BUNDLE_IDENTIFIER"] || "com.deveshkakkar.StandbyDeskDashboard.Widget")
}
File.write(generated_config_path, generated_values.map { |key, value| "#{key} = #{value}\n" }.join)

project = Xcodeproj::Project.new(project_path)
project.root_object.attributes["LastSwiftUpdateCheck"] = "1620"
project.root_object.attributes["LastUpgradeCheck"] = "1620"

app_target = project.new_target(:application, "StandbyDeskDashboard", :ios, "17.0")
widget_target = project.new_target(:app_extension, "StandbyDeskDashboardWidget", :ios, "17.0")
unit_target = project.new_target(:unit_test_bundle, "StandbyDeskDashboardTests", :ios, "17.0")
ui_target = project.new_target(:ui_test_bundle, "StandbyDeskDashboardUITests", :ios, "17.0")

app_target.add_dependency(widget_target)
unit_target.add_dependency(app_target)
ui_target.add_dependency(app_target)

def add_sources(project, target, group_name, relative_path)
  group = project.main_group.new_group(group_name, relative_path)
  source_files = Dir.glob(File.join(project.project_dir, relative_path, "**", "*.swift")).sort
  references = source_files.map { |path| group.new_file(path) }
  target.add_file_references(references)
  group
end

app_group = add_sources(project, app_target, "StandbyDeskDashboard", "StandbyDeskDashboard")
widget_group = add_sources(project, widget_target, "StandbyDeskDashboardWidget", "StandbyDeskDashboardWidget")
unit_group = add_sources(project, unit_target, "StandbyDeskDashboardTests", "StandbyDeskDashboardTests")
add_sources(project, ui_target, "StandbyDeskDashboardUITests", "StandbyDeskDashboardUITests")

shared_group = project.main_group.new_group("Shared", "Shared")
shared_files = Dir.glob(File.join(project.project_dir, "Shared", "**", "*.swift")).sort
  .map { |path| shared_group.new_file(path) }
app_target.add_file_references(shared_files)
widget_target.add_file_references(shared_files)

assets = app_group.new_file(File.join(project_root, "StandbyDeskDashboard", "Assets.xcassets"))
app_target.resources_build_phase.add_file_reference(assets)
scenes = app_group.new_file(File.join(project_root, "StandbyDeskDashboard", "WidehourScenes.xcassets"))
app_target.resources_build_phase.add_file_reference(scenes)

app_privacy_manifest = app_group.new_file(
  File.join(project_root, "StandbyDeskDashboard", "PrivacyInfo.xcprivacy")
)
app_target.resources_build_phase.add_file_reference(app_privacy_manifest)

widget_privacy_manifest = widget_group.new_file(
  File.join(project_root, "StandbyDeskDashboardWidget", "PrivacyInfo.xcprivacy")
)
widget_target.resources_build_phase.add_file_reference(widget_privacy_manifest)

test_resources = Dir.glob(
  File.join(project.project_dir, "StandbyDeskDashboardTests", "Fixtures", "**", "*")
).select { |path| File.file?(path) }
test_resources.each do |path|
  unit_target.resources_build_phase.add_file_reference(unit_group.new_file(path))
end

embed_extensions = app_target.new_copy_files_build_phase("Embed App Extensions")
embed_extensions.dst_subfolder_spec = "13"
embed_extensions.add_file_reference(widget_target.product_reference)

common_settings = {
  "IPHONEOS_DEPLOYMENT_TARGET" => "17.0",
  "SWIFT_VERSION" => "6.0",
  "TARGETED_DEVICE_FAMILY" => "1"
}

config_group = project.main_group.new_group("Config", "Config")
base_config = config_group.new_file(File.join(project_root, "Config", "Base.xcconfig"))
simulator_config = config_group.new_file(File.join(project_root, "Config", "Simulator.xcconfig"))

project.build_configurations.each do |configuration|
  configuration.base_configuration_reference = base_config
end

project.build_configurations.each do |configuration|
  configuration.build_settings.merge!(common_settings)
end

app_target.build_configurations.each do |configuration|
  configuration.build_settings.merge!(common_settings).merge!(
    "ASSETCATALOG_COMPILER_APPICON_NAME" => "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME" => "AccentColor",
    "CODE_SIGN_STYLE" => "Automatic",
    "CODE_SIGN_ENTITLEMENTS" => "StandbyDeskDashboard/StandbyDeskDashboard.entitlements",
    "CURRENT_PROJECT_VERSION" => "1",
    "DEVELOPMENT_TEAM" => "$(SIGNING_TEAM)",
    "GENERATE_INFOPLIST_FILE" => "NO",
    "INFOPLIST_FILE" => "StandbyDeskDashboard/Info.plist",
    "MARKETING_VERSION" => "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER" => "$(APP_BUNDLE_IDENTIFIER)",
    "PRODUCT_NAME" => "$(TARGET_NAME)",
    "SWIFT_EMIT_LOC_STRINGS" => "YES"
  )
end

widget_target.build_configurations.each do |configuration|
  configuration.build_settings.merge!(common_settings).merge!(
    "APPLICATION_EXTENSION_API_ONLY" => "YES",
    "CODE_SIGN_ENTITLEMENTS" => "StandbyDeskDashboardWidget/StandbyDeskDashboardWidget.entitlements",
    "CODE_SIGN_STYLE" => "Automatic",
    "CURRENT_PROJECT_VERSION" => "1",
    "GENERATE_INFOPLIST_FILE" => "NO",
    "INFOPLIST_FILE" => "StandbyDeskDashboardWidget/Info.plist",
    "MARKETING_VERSION" => "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER" => "$(WIDGET_BUNDLE_IDENTIFIER)",
    "PRODUCT_NAME" => "$(TARGET_NAME)",
    "SKIP_INSTALL" => "YES"
  )
end

# The simulator override is intentionally opt-in via xcodebuild -xcconfig, so a
# developer device build still follows normal signing and entitlement checks.
simulator_config # retain a project reference for checked-in generator output

unit_target.build_configurations.each do |configuration|
  configuration.build_settings.merge!(common_settings).merge!(
    "BUNDLE_LOADER" => "$(TEST_HOST)",
    "GENERATE_INFOPLIST_FILE" => "YES",
    "PRODUCT_BUNDLE_IDENTIFIER" => "com.deveshkakkar.StandbyDeskDashboardTests",
    "TEST_HOST" => "$(BUILT_PRODUCTS_DIR)/StandbyDeskDashboard.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/StandbyDeskDashboard"
  )
end

ui_target.build_configurations.each do |configuration|
  configuration.build_settings.merge!(common_settings).merge!(
    "GENERATE_INFOPLIST_FILE" => "YES",
    "PRODUCT_BUNDLE_IDENTIFIER" => "com.deveshkakkar.StandbyDeskDashboardUITests",
    "TEST_TARGET_NAME" => "StandbyDeskDashboard"
  )
end

project.targets.each do |target|
  target.frameworks_build_phase.files.to_a.each(&:remove_from_project)
end
project.files
  .select { |file| file.path&.end_with?("Foundation.framework") }
  .each(&:remove_from_project)

project.save

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app_target)
scheme.add_test_target(unit_target)
scheme.add_test_target(ui_target)
scheme.set_launch_target(app_target)
scheme.save_as(project_path, "StandbyDeskDashboard", true)

widget_scheme = Xcodeproj::XCScheme.new
widget_scheme.add_build_target(widget_target)
widget_scheme.save_as(project_path, "StandbyDeskDashboardWidget", true)

def write_test_plan(path, app_target, test_targets)
  plan = {
    "configurations" => [
      {
        "id" => "00000000-0000-0000-0000-000000000001",
        "name" => "Default",
        "options" => {}
      }
    ],
    "defaultOptions" => {
      "targetForVariableExpansion" => {
        "containerPath" => "container:StandbyDeskDashboard.xcodeproj",
        "identifier" => app_target.uuid,
        "name" => app_target.name
      }
    },
    "testTargets" => test_targets.map do |target|
      {
        "parallelizable" => true,
        "target" => {
          "containerPath" => "container:StandbyDeskDashboard.xcodeproj",
          "identifier" => target.uuid,
          "name" => target.name
        }
      }
    end,
    "version" => 1
  }

  File.write(path, JSON.pretty_generate(plan) + "\n")
end

write_test_plan(File.join(project_root, "UnitIntegration.xctestplan"), app_target, [unit_target])
write_test_plan(File.join(project_root, "UI.xctestplan"), app_target, [ui_target])

scheme_path = File.join(project_path, "xcshareddata", "xcschemes", "StandbyDeskDashboard.xcscheme")
scheme_contents = File.read(scheme_path)
scheme_contents.sub!(%r{\s*<Testables>.*?</Testables>}m, <<~XML.chomp)

      <TestPlans>
         <TestPlanReference
            reference = "container:UnitIntegration.xctestplan"
            default = "YES">
         </TestPlanReference>
         <TestPlanReference
            reference = "container:UI.xctestplan">
         </TestPlanReference>
      </TestPlans>
XML
File.write(scheme_path, scheme_contents)

puts "Generated #{project_path}"
