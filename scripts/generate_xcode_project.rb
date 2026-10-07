#!/usr/bin/env ruby

require "fileutils"
require "xcodeproj"

repository_root = File.expand_path("..", __dir__)
project_root = File.join(repository_root, "StandbyDeskDashboard")
project_path = File.join(project_root, "StandbyDeskDashboard.xcodeproj")

FileUtils.rm_rf(project_path)

project = Xcodeproj::Project.new(project_path)
project.root_object.attributes["LastSwiftUpdateCheck"] = "1620"
project.root_object.attributes["LastUpgradeCheck"] = "1620"

app_target = project.new_target(:application, "StandbyDeskDashboard", :ios, "17.0")
unit_target = project.new_target(:unit_test_bundle, "StandbyDeskDashboardTests", :ios, "17.0")
ui_target = project.new_target(:ui_test_bundle, "StandbyDeskDashboardUITests", :ios, "17.0")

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
add_sources(project, unit_target, "StandbyDeskDashboardTests", "StandbyDeskDashboardTests")
add_sources(project, ui_target, "StandbyDeskDashboardUITests", "StandbyDeskDashboardUITests")

assets = app_group.new_file(File.join(project_root, "StandbyDeskDashboard", "Assets.xcassets"))
app_target.resources_build_phase.add_file_reference(assets)

common_settings = {
  "IPHONEOS_DEPLOYMENT_TARGET" => "17.0",
  "SWIFT_VERSION" => "6.0",
  "TARGETED_DEVICE_FAMILY" => "1"
}

project.build_configurations.each do |configuration|
  configuration.build_settings.merge!(common_settings)
end

app_target.build_configurations.each do |configuration|
  configuration.build_settings.merge!(common_settings).merge!(
    "ASSETCATALOG_COMPILER_APPICON_NAME" => "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME" => "AccentColor",
    "CODE_SIGN_STYLE" => "Automatic",
    "CURRENT_PROJECT_VERSION" => "1",
    "DEVELOPMENT_TEAM" => "",
    "GENERATE_INFOPLIST_FILE" => "YES",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation" => "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents" => "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation" => "YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone" => "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
    "MARKETING_VERSION" => "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER" => "com.deveshkakkar.StandbyDeskDashboard",
    "PRODUCT_NAME" => "$(TARGET_NAME)",
    "SWIFT_EMIT_LOC_STRINGS" => "YES"
  )
end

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

project.save

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app_target)
scheme.add_test_target(unit_target)
scheme.add_test_target(ui_target)
scheme.set_launch_target(app_target)
scheme.save_as(project_path, "StandbyDeskDashboard", true)

puts "Generated #{project_path}"
