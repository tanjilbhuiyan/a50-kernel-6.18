/* SPDX-License-Identifier: GPL-2.0-only */
/* EGL pbuffer rendering and readback through the Android GLES loader. */
#include <EGL/egl.h>
#include <GLES2/gl2.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

static const char *vertex_src =
	"attribute vec2 p; varying vec2 uv; void main() {"
	"  uv = p * 0.5 + 0.5; gl_Position = vec4(p, 0.0, 1.0); }";
static const char *fragment_src =
	"precision highp float; varying vec2 uv; uniform float frame;"
	"void main() {"
	"  float v = length(uv - vec2(0.5));"
	"  for (int j = 0; j < 24; ++j) v = fract(sin(v + frame) * 15.0);"
	"  gl_FragColor = vec4(0.25, 0.5, v, 1.0); }";

static GLuint shader(GLenum type, const char *src)
{
	GLuint id = glCreateShader(type);
	GLint ready;
	char info[512];

	glShaderSource(id, 1, &src, NULL);
	glCompileShader(id);
	glGetShaderiv(id, GL_COMPILE_STATUS, &ready);
	if (!ready) {
		glGetShaderInfoLog(id, sizeof(info), NULL, info);
		fprintf(stderr, "shader: %s\n", info);
		exit(1);
	}
	return id;
}

static double now(void)
{
	struct timespec ts;

	if (clock_gettime(CLOCK_MONOTONIC, &ts))
		exit(1);
	return ts.tv_sec + ts.tv_nsec / 1e9;
}

int main(void)
{
	const EGLint mode[] = { EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE,
		EGL_OPENGL_ES2_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_NONE };
	const EGLint ctx_args[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
	const EGLint surface_args[] = { EGL_WIDTH, 512, EGL_HEIGHT, 512, EGL_NONE };
	const GLfloat vertices[] = {-1, -1, 3, -1, -1, 3};
	EGLDisplay display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
	EGLint configs;
	EGLConfig config;
	EGLContext context;
	EGLSurface surface;
	GLuint program, vs, fs;
	GLint linked, frame;
	unsigned char pixel[4];
	unsigned int frames = 0;
	double start, elapsed;

	if (display == EGL_NO_DISPLAY || !eglInitialize(display, NULL, NULL) ||
	    !eglBindAPI(EGL_OPENGL_ES_API) || !eglChooseConfig(display, mode, &config, 1, &configs) ||
	    !configs)
		goto egl_error;
	context = eglCreateContext(display, config, EGL_NO_CONTEXT, ctx_args);
	surface = eglCreatePbufferSurface(display, config, surface_args);
	if (context == EGL_NO_CONTEXT || surface == EGL_NO_SURFACE ||
	    !eglMakeCurrent(display, surface, surface, context))
		goto egl_error;
	printf("GL_VENDOR=%s\nGL_RENDERER=%s\nGL_VERSION=%s\n", glGetString(GL_VENDOR),
	       glGetString(GL_RENDERER), glGetString(GL_VERSION));
	vs = shader(GL_VERTEX_SHADER, vertex_src);
	fs = shader(GL_FRAGMENT_SHADER, fragment_src);
	program = glCreateProgram();
	glAttachShader(program, vs);
	glAttachShader(program, fs);
	glBindAttribLocation(program, 0, "p");
	glLinkProgram(program);
	glGetProgramiv(program, GL_LINK_STATUS, &linked);
	if (!linked) {
		fprintf(stderr, "could not link program\n");
		return 1;
	}
	glUseProgram(program);
	frame = glGetUniformLocation(program, "frame");
	glViewport(0, 0, 512, 512);
	glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, vertices);
	glEnableVertexAttribArray(0);
	for (int i = 0; i < 8; ++i) {
		glUniform1f(frame, (float)i / 64);
		glDrawArrays(GL_TRIANGLES, 0, 3);
		glFinish();
	}
	start = now();
	do {
		glUniform1f(frame, (float)(frames % 64) / 64);
		glDrawArrays(GL_TRIANGLES, 0, 3);
		glFinish();
		++frames;
		elapsed = now() - start;
	} while (elapsed < 3);
	glReadPixels(256, 256, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
	printf("frames=%u elapsed=%.4f fps=%.2f pixel=%u,%u,%u,%u\n", frames, elapsed,
	       frames / elapsed, pixel[0], pixel[1], pixel[2], pixel[3]);
	if (glGetError() != GL_NO_ERROR || abs(pixel[0] - 64) > 1 || abs(pixel[1] - 128) > 1)
		return 1;
	glDeleteProgram(program);
	glDeleteShader(vs);
	glDeleteShader(fs);
	eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
	eglDestroySurface(display, surface);
	eglDestroyContext(display, context);
	eglTerminate(display);
	return 0;

egl_error:
	fprintf(stderr, "EGL setup failed: %#x\n", eglGetError());
	return 1;
}
