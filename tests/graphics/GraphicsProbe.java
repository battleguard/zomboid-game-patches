import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import org.lwjgl.glfw.GLFWErrorCallback;
import org.lwjgl.opengl.GL;
import static org.lwjgl.glfw.GLFW.*;
import static org.lwjgl.opengl.GL11.*;

public class GraphicsProbe {
    private static Process capture(String output, boolean video) throws Exception {
        Files.createDirectories(Path.of("capture"));
        var command = new ProcessBuilder("ffmpeg", "-nostdin", "-y", "-loglevel", "error",
                "-f", "x11grab", "-draw_mouse", "0", "-video_size", "960x640",
                "-framerate", "12", "-i", System.getenv("DISPLAY"));
        command.command().addAll(video
                ? java.util.List.of("-t", "3", "-c:v", "libx264", "-pix_fmt", "yuv420p")
                : java.util.List.of("-frames:v", "1"));
        command.command().add("capture/" + output);
        return command.inheritIO().start();
    }

    private static void verify(Process process) throws Exception {
        if (!process.waitFor(15, java.util.concurrent.TimeUnit.SECONDS)) {
            process.destroyForcibly();
            throw new IllegalStateException("Capture timed out");
        }
        if (process.exitValue() != 0) throw new IllegalStateException("Capture failed");
    }

    public static void main(String[] args) throws Exception {
        String mode = args.length == 0 ? "none" : args[0];
        boolean screenshots = mode.equals("screenshots") || mode.equals("both");
        boolean video = mode.equals("video") || mode.equals("both");
        System.out.println(System.getProperty("os.name") + " Java " + Runtime.version());
        GLFWErrorCallback.createPrint(System.err).set();
        if (!glfwInit()) throw new IllegalStateException("GLFW initialization failed");
        long window = 0;
        try {
            window = glfwCreateWindow(960, 640, "Graphics probe", 0, 0);
            if (window == 0) throw new IllegalStateException("Window creation failed");
            glfwSetWindowPos(window, 0, 0);
            glfwMakeContextCurrent(window);
            var caps = GL.createCapabilities();
            System.out.println("Vendor: " + glGetString(GL_VENDOR));
            System.out.println("Renderer: " + glGetString(GL_RENDERER));
            System.out.println("OpenGL: " + glGetString(GL_VERSION));
            System.out.println("OpenGL 3.3: " + caps.OpenGL33);
            System.out.println("Max texture size: " + glGetInteger(GL_MAX_TEXTURE_SIZE));
            var pixel = ByteBuffer.allocateDirect(4);
            Process recorder = null;
            for (int frame = 0; frame < 3; frame++) {
                glClearColor(frame == 0 ? 1 : 0, frame == 1 ? 1 : 0, frame == 2 ? 1 : 0, 1);
                glClear(GL_COLOR_BUFFER_BIT);
                glReadPixels(480, 320, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
                if (glGetError() != GL_NO_ERROR) throw new IllegalStateException("OpenGL error");
                for (int c = 0; c < 3; c++) {
                    if ((pixel.get(c) & 255) != (frame == c ? 255 : 0))
                        throw new IllegalStateException("Unexpected pixel on frame " + frame);
                }
                glfwSwapBuffers(window);
                glfwPollEvents();
                if (video && frame == 0) recorder = capture("probe.mp4", true);
                if (screenshots) verify(capture("frame-" + frame + ".png", false));
                if (video) Thread.sleep(850);
            }
            if (recorder != null) verify(recorder);
            System.out.println("PASS: 3 frames rendered and verified");
        } finally {
            if (window != 0) glfwDestroyWindow(window);
            glfwTerminate();
        }
    }
}
