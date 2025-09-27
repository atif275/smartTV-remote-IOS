platform :ios, '14.0'

project 'Demo/Demo/Demo.xcodeproj'

target 'Demo' do
  use_frameworks!
  
  # Existing pods...
  
  # Google Cast SDK
  pod 'google-cast-sdk'
  pod 'GCDWebServer'
  
  # Set deployment target for Protobuf
  post_install do |installer|
    installer.pods_project.targets.each do |target|
      target.build_configurations.each do |config|
        config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '14.0'
      end
    end
  end
end