# Android TV Remote Control iOS App

An iOS application that allows you to control your Android TV from your iPhone using network connectivity.

## Prerequisites

- Xcode 14.0 or later
- iOS 14.0 or later
- Android TV device
- Both devices (iPhone and Android TV) must be on the same WiFi network

## Installation

1. Clone the repository:

```bash
git clone https://github.com/hassansys2/androidtv_iOS.git
cd androidtv_iOS
```

3. Open the project in Xcode:

```bash
open androidtv_iOS.xcodeproj
```

## Android TV Setup

1. Enable Developer Options on your Android TV:
   - Go to **Settings > About**
   - Find **"Build number"** and click it 7 times
   - You'll see a message that you're now a developer

2. Enable Required Debugging Options:
   - Go back to **Settings**
   - Go to **Developer options**
   - Enable **"Network debugging"**
   - Enable **"Remote control debugging"**

3. Get your TV's IP address:
   - Go to **Settings > Network > Status**
   - Note down the IP address (e.g., `192.168.0.119`)

## Running the App

1. Update the TV IP address in the code:
   - Open `ViewController.swift`
   - Find the `connectTapped()` method
   - Replace the IP address with your TV's IP address:

```swift
remoteManager.connect(host: "YOUR_TV_IP_ADDRESS")
```

2. Build and run the project in Xcode:
   - Select your target iOS device or simulator
   - Click the **Run** button or press `⌘R`

## Using the App

1. **Connection:**
   - Ensure both devices are on the same WiFi network
   - Launch the app on your iPhone
   - Tap the **"Connect"** button
   - A pairing code will appear on your TV screen
   - Enter the code in the app's pairing dialog
   - Tap **"Pair"**

2. **Available Controls:**
   - Volume Up/Down
   - Netflix launch
   - Theme toggle (Light/Dark mode)
   - Custom code input

## ROKU TV Setup
- **Initially it ask for the device you can select Roku from there
- **Secondly from the setting you can switch device 
- **Discovery will automatically list the rku devices nearby on the same network 

## Troubleshooting

- **If connection fails:**
  - Verify both devices are on the same network
  - Check if the TV's IP address is correct
  - Ensure developer options are enabled
  - Restart both the TV and the app

- **If pairing fails:**
  - Make sure you entered the correct pairing code
  - Try restarting the pairing process
  - Check if the TV is showing the pairing code

## Project Structure

The project consists of several key components:
- `RemoteTVManager`: Handles TV communication
- `PairingManager`: Manages the pairing process
- `ConnectionAlert`: UI for pairing code entry
- `Views`: Main UI components
- `ViewController`: Main app logic

# YouTube Video Extractor Microservice

This microservice extracts direct video URLs from YouTube links using yt-dlp, which can then be cast to Chromecast devices.

## Setup Instructions

1. Install Python 3.7 or higher if not already installed.

2. Install the required dependencies:
   ```
   pip install -r requirements.txt
   ```

3. Run the microservice:
   ```
   python youtube_extractor.py
   ```

4. The microservice will start on port 5000 by default. You can change this by setting the PORT environment variable.

## API Usage

The microservice exposes a simple REST API:

### Extract Direct Video URL

```
GET /extract?url=https://www.youtube.com/watch?v=VIDEO_ID
```

#### Response

```json
{
  "url": "https://direct-video-url.mp4",
  "title": "Video Title",
  "thumbnail": "https://thumbnail-url.jpg",
  "duration": 120
}
```

## Integration with iOS App

1. Update the `serverURL` in `LinkInputViewController.swift` to point to your microservice:

```swift
// Replace with your actual server URL
let serverURL = "http://your-server-address:5000/extract?url=\(urlToUse)"
```

2. Make sure your iOS app can access the microservice (they should be on the same network or the microservice should be publicly accessible).

## Troubleshooting

- If you encounter SSL certificate issues, you may need to add the following to your iOS app's Info.plist:
  ```xml
  <key>NSAppTransportSecurity</key>
  <dict>
      <key>NSAllowsArbitraryLoads</key>
      <true/>
  </dict>
  ```

- If the microservice is not accessible from your iOS app, check your firewall settings and make sure the port is open.

- If yt-dlp fails to extract the video URL, try updating it to the latest version:
  ```
  pip install --upgrade yt-dlp
  ```
