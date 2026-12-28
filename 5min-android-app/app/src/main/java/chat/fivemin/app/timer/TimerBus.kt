package chat.fivemin.app.timer

import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow

object TimerBus {
    data class FinishEvent(val sessionId: Long = -1L)

    enum class Command { STARTED, PAUSED, RESUMED, RESET }

    private val _finished = MutableSharedFlow<FinishEvent>(extraBufferCapacity = 1)
    val finished: SharedFlow<FinishEvent> = _finished.asSharedFlow()

    private val _commands = MutableSharedFlow<Command>(extraBufferCapacity = 8)
    val commands: SharedFlow<Command> = _commands.asSharedFlow()

    fun publishFinished(sessionId: Long = -1L) {
        _finished.tryEmit(FinishEvent(sessionId))
    }

    fun publish(command: Command) {
        _commands.tryEmit(command)
    }
}
