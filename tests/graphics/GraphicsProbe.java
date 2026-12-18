import java.nio.ByteBuffer;
import org.lwjgl.glfw.GLFWErrorCallback;
import org.lwjgl.opengl.GL;
import static org.lwjgl.glfw.GLFW.*;
import static org.lwjgl.opengl.GL11.*;

public class GraphicsProbe {
    public static void main(String[] args) {
        System.out.println(System.getProperty("os.name") + " Java " + Runtime.version());
        GLFWErrorCallback.createPrint(System.err).set();
        if (!glfwInit()) throw new IllegalStateException("GLFW initialization failed");
        long window = 0;
        try {
            window = glfwCreateWindow(960, 640, "Graphics probe", 0, 0);
            if (window == 0) throw new IllegalStateException("Window creation failed");
            glfwMakeContextCurrent(window);
            var caps = GL.createCapabilities();
            System.out.println("Vendor: " + glGetString(GL_VENDOR));
            System.out.println("Renderer: " + glGetString(GL_RENDERER));
            System.out.println("OpenGL: " + glGetString(GL_VERSION));
            System.out.println("OpenGL 3.3: " + caps.OpenGL33);
            System.out.println("Max texture size: " + glGetInteger(GL_MAX_TEXTURE_SIZE));
            var pixel = ByteBuffer.allocateDirect(4);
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
            }
            System.out.println("PASS: 3 frames rendered and verified");
        } finally {
            if (window != 0) glfwDestroyWindow(window);
            glfwTerminate();
        }
    }
}
