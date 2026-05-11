import SwiftUI

struct ContentView: View {
    @State private var playerY: CGFloat = 0
    @State private var velocityY: CGFloat = 0
    @State private var obstacles: [Obstacle] = []
    @State private var score: Int = 0
    @State private var highScore: Int = 0
    @State private var isGameOver: Bool = false
    @State private var isLoopRunning: Bool = false
    @State private var spawnTimer: CGFloat = 0
    @State private var worldTime: CGFloat = 0

    private let groundHeight: CGFloat = 96
    private let playerSize: CGFloat = 44
    private let gravity: CGFloat = 1900
    private let jumpVelocity: CGFloat = 760
    private let obstacleSpeed: CGFloat = 300
    private let spawnInterval: CGFloat = 1.0

    var body: some View {
        GeometryReader { geo in
            let worldHeight = geo.size.height
            let worldWidth = geo.size.width
            let playerBaseY = worldHeight - groundHeight - playerSize / 2

            ZStack {
                marioStyleSky

                MarioCloud(x: worldWidth * 0.2, y: 90, size: 62)
                MarioCloud(x: worldWidth * 0.75, y: 130, size: 78)

                brickGround
                    .frame(height: groundHeight)
                    .position(x: worldWidth / 2, y: worldHeight - groundHeight / 2)

                ForEach(obstacles) { obstacle in
                    AnimalBoxView(animal: obstacle.animal, time: worldTime, phase: obstacle.phase)
                        .frame(width: obstacle.width, height: obstacle.height)
                        .position(
                            x: obstacle.x,
                            y: worldHeight - groundHeight - obstacle.baseY - obstacle.height / 2 + obstacle.verticalOffset(at: worldTime)
                        )
                }

                PlumberRunnerView(time: worldTime)
                    .frame(width: playerSize, height: playerSize)
                    .position(x: 92, y: playerBaseY - playerY)
                    .shadow(color: .black.opacity(0.18), radius: 2, y: 2)

                VStack(alignment: .leading, spacing: 8) {
                    Text("COINS: \(score)")
                    Text("BEST: \(highScore)")
                }
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(12)
                .background(Color.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 10))
                .padding(.top, 18)
                .padding(.leading, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                if isGameOver {
                    VStack(spacing: 12) {
                        Text("GAME OVER")
                            .font(.system(size: 36, weight: .black, design: .rounded))
                            .foregroundStyle(.white)

                        Text("COINS: \(score)")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Button("再玩一次") {
                            restartGame()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 26)
                    .padding(.vertical, 22)
                    .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 18))
                }
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                jumpIfPossible()
            }
            .onAppear {
                startGameLoopIfNeeded(worldWidth: worldWidth)
            }
            .onChange(of: worldWidth) { _, newWidth in
                startGameLoopIfNeeded(worldWidth: newWidth)
            }
            .focusable()
            .onKeyPress(.space) {
                jumpIfPossible()
                return .handled
            }
        }
    }

    private var marioStyleSky: some View {
        LinearGradient(
            colors: [
                Color(red: 0.38, green: 0.72, blue: 0.98),
                Color(red: 0.61, green: 0.83, blue: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var brickGround: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(Color(red: 0.78, green: 0.50, blue: 0.30))

            Rectangle()
                .fill(Color(red: 0.50, green: 0.30, blue: 0.16))
                .frame(height: 34)
                .offset(y: 62)

            HStack(spacing: 0) {
                ForEach(0..<18, id: \.self) { _ in
                    Rectangle()
                        .stroke(Color.black.opacity(0.14), lineWidth: 1)
                        .background(Color.clear)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 4)
            .frame(height: 34)
            .offset(y: 62)
        }
    }

    private func startGameLoopIfNeeded(worldWidth: CGFloat) {
        guard !isLoopRunning, worldWidth > 0 else { return }
        isLoopRunning = true

        Task {
            let deltaTime: CGFloat = 1.0 / 60.0

            while isLoopRunning {
                await MainActor.run {
                    update(deltaTime: deltaTime, worldWidth: worldWidth)
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func update(deltaTime: CGFloat, worldWidth: CGFloat) {
        guard !isGameOver else { return }

        worldTime += deltaTime

        velocityY -= gravity * deltaTime
        playerY += velocityY * deltaTime

        if playerY < 0 {
            playerY = 0
            velocityY = 0
        }

        for index in obstacles.indices {
            obstacles[index].x -= obstacleSpeed * deltaTime
        }

        obstacles.removeAll { $0.x + $0.width / 2 < 0 }

        spawnTimer += deltaTime
        if spawnTimer >= spawnInterval {
            spawnTimer = 0
            spawnObstacle(worldWidth: worldWidth)
        }

        score += 1
        highScore = max(highScore, score)

        checkCollision(playerX: 92, worldHeight: worldWidth)
    }

    private func spawnObstacle(worldWidth: CGFloat) {
        let animals = ["🐢", "🦊", "🐸", "🐰", "🐱", "🐼"]
        let width: CGFloat = 44
        let height: CGFloat = 44
        let isFloating = Bool.random()
        let baseY: CGFloat = isFloating ? CGFloat.random(in: 70...130) : 0

        obstacles.append(
            Obstacle(
                x: worldWidth + width,
                width: width,
                height: height,
                baseY: baseY,
                animal: animals.randomElement() ?? "🐢",
                phase: CGFloat.random(in: 0...(2 * .pi))
            )
        )
    }

    private func checkCollision(playerX: CGFloat, worldHeight: CGFloat) {
        let playerRect = CGRect(
            x: playerX - playerSize / 2,
            y: -playerY - playerSize,
            width: playerSize,
            height: playerSize
        )

        for obstacle in obstacles {
            let yOffset = obstacle.baseY + obstacle.verticalOffset(at: worldTime)
            let obstacleRect = CGRect(
                x: obstacle.x - obstacle.width / 2,
                y: -(yOffset + obstacle.height),
                width: obstacle.width,
                height: obstacle.height
            )

            if playerRect.intersects(obstacleRect) {
                isGameOver = true
                return
            }
        }
    }

    private func jumpIfPossible() {
        guard !isGameOver else { return }
        if playerY <= 0.5 {
            velocityY = jumpVelocity
        }
    }

    private func restartGame() {
        playerY = 0
        velocityY = 0
        obstacles.removeAll()
        score = 0
        spawnTimer = 0
        worldTime = 0
        isGameOver = false
    }
}

private struct Obstacle: Identifiable {
    let id = UUID()
    var x: CGFloat
    let width: CGFloat
    let height: CGFloat
    let baseY: CGFloat
    let animal: String
    let phase: CGFloat

    func verticalOffset(at time: CGFloat) -> CGFloat {
        if baseY == 0 {
            return 0
        }
        return sin((time * 4) + phase) * 7
    }
}

private struct AnimalBoxView: View {
    let animal: String
    let time: CGFloat
    let phase: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(red: 0.82, green: 0.48, blue: 0.22))
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color(red: 0.40, green: 0.22, blue: 0.10), lineWidth: 3)

            Text(animal)
                .font(.system(size: 24))
                .scaleEffect(1 + sin((time * 8) + phase) * 0.06)
                .offset(y: sin((time * 8) + phase) * 2)
        }
    }
}

private struct PlumberRunnerView: View {
    let time: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9)
                .fill(Color(red: 0.08, green: 0.32, blue: 0.76))
                .frame(width: 30, height: 26)
                .offset(y: 9)

            RoundedRectangle(cornerRadius: 6)
                .fill(Color(red: 0.88, green: 0.14, blue: 0.14))
                .frame(width: 34, height: 12)
                .offset(y: -10)

            Circle()
                .fill(Color(red: 0.98, green: 0.82, blue: 0.68))
                .frame(width: 20, height: 20)
                .offset(y: -2)

            Rectangle()
                .fill(Color(red: 0.62, green: 0.30, blue: 0.18))
                .frame(width: 12, height: 3)
                .offset(x: -2, y: 0)

            Circle()
                .fill(.white)
                .frame(width: 4, height: 4)
                .offset(x: 4, y: -4)

            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.14, green: 0.14, blue: 0.18))
                .frame(width: 6, height: 11)
                .offset(x: -7, y: 16 + sin(time * 10) * 2)

            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.14, green: 0.14, blue: 0.18))
                .frame(width: 6, height: 11)
                .offset(x: 7, y: 16 - sin(time * 10) * 2)
        }
    }
}

private struct MarioCloud: View {
    let x: CGFloat
    let y: CGFloat
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(.white.opacity(0.95))
                .frame(width: size * 0.6, height: size * 0.6)
                .offset(x: -size * 0.22)
            Circle()
                .fill(.white.opacity(0.95))
                .frame(width: size * 0.72, height: size * 0.72)
            Circle()
                .fill(.white.opacity(0.95))
                .frame(width: size * 0.52, height: size * 0.52)
                .offset(x: size * 0.25)
        }
        .position(x: x, y: y)
    }
}

#Preview {
    ContentView()
}
